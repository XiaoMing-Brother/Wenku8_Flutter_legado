package org.mewx.wenku8_flutter

import java.io.DataInputStream
import java.io.File
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.InflaterInputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

internal object IllustratedImport {
    private val digits = Regex("[0-9]+")
    private val extensions = setOf("jpg", "jpeg", "png", "gif", "webp")
    fun isImage(name: String) = name.substringAfterLast('.', "").lowercase() in extensions
    fun sortKey(name: String) = digits.replace(name.lowercase()) {
        it.value.trimStart('0').padStart(20, '0')
    }

    fun pack(output: File, names: List<String>, open: (Int) -> InputStream) {
        require(names.size in 1..10000) { "漫画最多支持 10000 页" }
        var total = 0L
        val buffer = ByteArray(65536)
        ZipOutputStream(output.outputStream().buffered()).use { zip ->
            zip.setLevel(0)
            names.forEachIndexed { index, name ->
                zip.putNextEntry(ZipEntry("$index." + name.substringAfterLast('.')))
                var size = 0L
                open(index).use { input ->
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        total += count
                        size += count
                        require(size <= 8388608 && total <= BookArchiveImport.MAX_ARCHIVE) {
                            "单页图片超过 8 MiB 或漫画超过 512 MiB"
                        }
                        zip.write(buffer, 0, count)
                    }
                }
                require(size > 0) { "图片为空" }
                zip.closeEntry()
            }
        }
    }

    fun comic(source: BookDocumentInput, writer: BookEpubWriter) {
        source.zip().use { archive ->
            require(archive.entries.size <= 12000) { "漫画文件过多" }
            val pages = archive.entries.filter { entry ->
                !entry.isDirectory && isImage(entry.name) &&
                    entry.name.split('/').none { it.startsWith('.') || it == "__MACOSX" }
            }.sortedBy { sortKey(it.name) }
            require(pages.size in 1..10000 && pages.map { it.name }.toSet().size == pages.size) {
                "漫画为空、文件名重复或超过 10000 页"
            }
            // 关联文件可能只能顺序读取，先按归档顺序落盘，再按自然页码生成目录。
            archive.readEntries(pages) { entry, input ->
                require(entry.size in 1..8388608) { "漫画单页为空或超过 8 MiB" }
                writer.resource(entry.name, entry.name.substringAfterLast('.'), input)
            }
            writer.cover = pages.first().name
            pages.forEachIndexed { index, entry ->
                val folder = entry.name.substringBeforeLast('/', "")
                writer.heading(("$folder 第 " + (index + 1) + " 页").trim())
                writer.image(entry.name)
            }
        }
    }

    private fun DataInputStream.littleInt() = Integer.reverseBytes(readInt())
    private fun DataInputStream.bytes(count: Int) = ByteArray(count).also { readFully(it) }

    fun umd(source: BookDocumentInput, writer: BookEpubWriter, work: File) {
        val offsets = mutableListOf<Int>()
        val titles = mutableListOf<String>()
        val body = File(work, "umd-body")
        var expanded = 0L
        DataInputStream(source.inputStream().buffered()).use { input ->
            require(input.littleInt() == 0xde9a9b89.toInt()) { "UMD 文件头无效" }
            body.outputStream().buffered().use { output ->
                var marker = input.read()
                // 与 Legado UmdReader 一致，缺少主标题段时按 0 匹配附加标题块。
                var titleKey = 0
                val buffer = ByteArray(65536)
                while (marker == 35) {
                    val type = input.readUnsignedByte() + 256 * input.readUnsignedByte()
                    input.readUnsignedByte()
                    val data = input.bytes(input.readUnsignedByte() - 5)
                    when (type) {
                        1 -> require(data.firstOrNull()?.toInt() == 1) { "仅支持文字版 UMD" }
                        2 -> writer.title = data.toString(Charsets.UTF_16LE)
                        3 -> writer.author = data.toString(Charsets.UTF_16LE)
                        132 -> titleKey = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN).int
                    }
                    marker = input.read()
                    while (marker == 36) {
                        val key = input.littleInt()
                        val size = input.littleInt() - 9
                        require(size in 0..8388608) { "UMD 数据块大小无效" }
                        val block = input.bytes(size)
                        when {
                            type == 131 -> {
                                require(size % 4 == 0 && size <= 40000) { "UMD 目录异常" }
                                val table = ByteBuffer.wrap(block).order(ByteOrder.LITTLE_ENDIAN)
                                while (table.hasRemaining()) offsets.add(table.int)
                            }
                            type == 132 && key == titleKey -> {
                                val table = DataInputStream(block.inputStream())
                                while (table.available() > 0) {
                                    require(titles.size < 10000) { "UMD 章节过多" }
                                    titles.add(table.bytes(table.readUnsignedByte()).toString(Charsets.UTF_16LE))
                                }
                            }
                            type == 132 || type == 10 || type == 241 -> {
                                InflaterInputStream(block.inputStream()).use { compressed ->
                                    while (true) {
                                        val count = compressed.read(buffer)
                                        if (count < 0) break
                                        expanded += count
                                        require(expanded <= BookTextDecoder.MAX_TEXT) { "UMD 正文超过限制" }
                                        output.write(buffer, 0, count)
                                    }
                                }
                            }
                        }
                        marker = input.read()
                    }
                }
            }
        }
        require(expanded > 0 && expanded % 2 == 0L) { "UMD 正文为空或损坏" }
        if (offsets.isEmpty()) offsets.add(0)
        require(offsets.first() == 0) { "UMD 章节起点无效" }
        DataInputStream(body.inputStream().buffered()).use { input ->
            offsets.forEachIndexed { index, offset ->
                val end = offsets.getOrNull(index + 1) ?: expanded.toInt()
                require(end in offset..expanded.toInt() && end % 2 == 0) { "UMD 章节位置无效" }
                writer.heading(titles.getOrNull(index) ?: "第 "+(index + 1)+" 章")
                var left = end - offset
                while (left > 0) {
                    val count = minOf(left, 131072)
                    val bytes = input.bytes(count)
                    left -= count
                    val split = left >= 2 && (bytes.last().toInt() and 255) in 0xd8..0xdb
                    val text = if (split) {
                        left -= 2
                        (bytes + input.bytes(2)).toString(Charsets.UTF_16LE)
                    } else bytes.toString(Charsets.UTF_16LE)
                    text.replace('\u2029', '\n').lineSequence().forEach(writer::text)
                }
            }
        }
    }
}
