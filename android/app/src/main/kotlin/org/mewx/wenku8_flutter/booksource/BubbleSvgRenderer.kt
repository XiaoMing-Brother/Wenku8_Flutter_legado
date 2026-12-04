package org.mewx.wenku8_flutter.booksource

import android.graphics.Bitmap
import android.graphics.Canvas
import android.util.Base64
import com.caverock.androidsvg.SVG
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream

/**
 * 把书源正文里的 SVG 段评气泡渲染成 PNG。
 *
 * 奇思妙想一类书源用 `data:image/svg+xml;base64,...` 生成气泡，
 * Legado 由 AndroidSVG 直接栅格化；这里复用同一套解析与绘制，
 * 保证气泡形状、文字和比例与源站点一致。
 */
internal object BubbleSvgRenderer {
    fun render(src: String, width: Int, height: Int): ByteArray? {
        val value = src.substringBefore(",{").trim()
        if (!value.startsWith("data:", ignoreCase = true)) return null
        val comma = value.indexOf(',')
        if (comma < 0) return null
        val header = value.substring(0, comma)
        if (!header.endsWith(";base64", ignoreCase = true)) return null
        val bytes = runCatching {
            Base64.decode(value.substring(comma + 1), Base64.DEFAULT)
        }.getOrNull() ?: return null
        val svg = runCatching {
            SVG.getFromInputStream(ByteArrayInputStream(bytes))
        }.getOrNull() ?: return null
        val targetWidth = width.coerceIn(8, 1024)
        val targetHeight = height.coerceIn(8, 1024)
        if (svg.documentViewBox == null) {
            val documentWidth = svg.documentWidth
            val documentHeight = svg.documentHeight
            if (documentWidth <= 0f || documentHeight <= 0f) return null
            svg.setDocumentViewBox(0f, 0f, documentWidth, documentHeight)
        }
        svg.setDocumentWidth("100%")
        svg.setDocumentHeight("100%")
        val bitmap = Bitmap.createBitmap(
            targetWidth,
            targetHeight,
            Bitmap.Config.ARGB_8888,
        )
        svg.renderToCanvas(Canvas(bitmap))
        val output = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
        bitmap.recycle()
        return output.toByteArray()
    }
}
