# RM 2.3.5B3 阅读器「文件处理方式」逆向分析报告

> 样本：`RM2.3.5B3.APK`（`E:\my_code\wenku\RM2.3.5B3.APK`，47.8 MB）
> 分析方式：jadx 全量反编译（`--no-res`，109 个类有反编译告警/个别方法 dump 失败）+ DEX 字符串/清单解析
> 反编译产物：`_apk_work/src/sources/`（15,714 个 .java）

---

## 0. 结论速览（TL;DR）

这个阅读器**不是一个「直接读 TXT/epub 原文件」的轻量阅读器，而是围绕「本地化 EPUB 目录」构建的重型引擎**：

1. **统一内部格式 = 解包后的 EPUB 目录**。任何书最终都落在 `filesDir/<uid>/books/<bookUuid>/` 下，是一棵**解压展开的 OEBPS 目录树**（含 `mimetype`、`META-INF/`、`OEBPS/`、`content.opf`、`toc.ncx/nav.xhtml`、`bookmarks` 等），而不是单一的 .epub 压缩包。
2. **TXT 会被「转成 EPUB」再入库**：自研 `TxtProcessor` 做编码探测（UTF‑16 BOM / UTF‑8 / GBK 回退）+ 章节正则切分（第X章/卷/回/节…）+ 192KB 分片，然后用模板生成 `container.xml / content.opf / toc.ncx / chapterN.html`，直接写成 EPUB 目录树。
3. **EPUB 导入 = 解包 + 归一化**：把外部 epub（或 rar/7z 类归档里的 epub）解包到书目录，自动处理「单层包裹目录」和 `__MACOSX` 垃圾，再定位 `META-INF/container.xml` 找真正的 OPF 根。
4. **渲染引擎是「QuickJS + 自研 org.epub.html 虚拟分页 + Compose 绘制」**：EPUB 的 XHTML/CFI 解析与分页在 JS 侧完成（`getVirtualPage()`/`isVirtualPageReady()` → `EpubPage`），Compose 侧用 `StaticPager/ReaderPagerState` 按「虚拟页」绘制。
5. **字体有专门处理链**：读取 `META-INF/.font-obfuscated` 标记，处理 EPUB 字体混淆（IDPF/Adobe 族），并用原生库 `libreamicro_font_subset.so` 做**字体子集化**瘦身。
6. **导出/云备份 = 重新打成 `book.epub`（zip）+ `cover`/`banner`/`bookmarks` 四件套**，用 SHA‑256 记录脏/版本（`book_sync_state`）。
7. 文件系统抽象基于 **Okio `FileSystem`/`Path`**（跨平台，兼容 Windows 反斜杠），支持 Compose Multiplatform 桌面端同源逻辑。

---

## 1. 样本与工程信息

| 项 | 值 |
|---|---|
| 包名 | `app.zhendong.reamicro` |
| versionName / Code | `2.3.5 beta` / `2340` |
| min / target SDK | 26 / 37（compileSdk 37） |
| ABI | 仅 `arm64-v8a` |
| 应用类型 | 商业化网络小说阅读器（含金币/VIP/签到"神龛"小游戏、微信/QQ/支付宝支付、OCR、TTS） |
| 主入口 | `app.zhendong.reamicro.MainActivity` |
| 文件 Provider | `io.github.vinceglb.filekit...FileKitFileProvider`（FileKit 文件选择库） |
| 权限 | INTERNET / ACCESS_LOCAL_NETWORK / ACCESS_NETWORK_STATE / CHANGE_WIFI_MULTICAST_STATE / POST_NOTIFICATIONS / FOREGROUND_SERVICE(_MEDIA_PLAYBACK) / WAKE_LOCK / ACCESS_WIFI_STATE（无存储权限，走 SAF） |

**原生库**（`lib/arm64-v8a/`）说明了能力边界：

- `lib7-Zip-JBinding.so` → 归档解包（RAR/RAR5/BZIP2 等）
- `libquickjs.so` + `com.dokar.quickjs` → JS 引擎（书源/规则/渲染桥）
- `libreamicro_font_subset.so` → 字体子集化
- `libmlkit_google_ocr_pipeline.so` + `assets/mlkit-google-ocr-models/*` → ML Kit OCR（拍图识字）
- `com.k2fsa.sherpa.onnx`（TTS/ASR 模型清单）→ 朗读/语音
- `libsentry*.so`、`libsqliteJni.so`、`libdatastore_shared_counter.so`、`libandroidx.graphics.path.so`

**UI 技术栈**：Jetpack Compose / Compose Multiplatform（`assets/composeResources/reamicro.composeapp...`、`org.jetbrains.compose.resources.AndroidContextProvider`）。Room + DataStore 持久化。

---

## 2. 文件子系统：Okio 抽象

反编译中大量出现的 `y38 / bm5 / pye / ha9 / ia9 / uw0 / q1f` 是 **Okio 的类型重命名**（`nid.java` 里 `Logger.getLogger("okio.Okio")` 可佐证）：

- `y38` = `okio.Path`：`h(name, normalize)`=`resolve`、`d()`=`parent`、`c()`=`name`、`a()`=`segments`、`toFile()`；内部 `y38.b = File.separator`，并显式处理 `\` 与盘符（`y38.j()`），因此支持 Windows 路径。
- `bm5`/`pk3.a` = `okio.FileSystem`（`SYSTEM`）：`list / metadata / exists / createDirectories / delete / sink / source`。
- `ha9`=BufferedSink、`ia9`=BufferedSource、`uw0`=Buffer、`q1f`=FileHandle。

即：**所有文件读写都经过一个跨平台文件系统接口**，同一套导入/解析逻辑可复用到桌面端。

---

## 3. 支持的「文件」类型与打开入口

从 `AndroidManifest.xml` 的 intent-filter 与代码可见的入口：

| 入口 | 触发 | 处理位置 |
|---|---|---|
| 外部「用其他应用打开」EPUB | `ACTION_VIEW` + `mimeType=application/epub+zip` | `MainActivity.l()` → scheme `content`/`file` → 协程派发导入 |
| 外部「打开」纯文本 | `ACTION_VIEW` + `mimeType=text/plain` | 同上（→ TXT→EPUB） |
| App 内「选择文件导入」 | FileKit 文件选择器（`io.github.vinceglb.filekit`） | `e12` case2：取 URI + `takePersistableUriPermission(read)` → `jn4/SetAutoScanDirectory` |
| SAF 目录「自动扫描导入」 | 选择目录 → 持久化 URI 权限 | `jn4`（toString = `SetAutoScanDirectory`）→ 遍历目录批量入库 |
| 桌面小组件打开书 | `app.zhendong.reamicro.widget.OPEN_BOOK` | `MainActivity.m()` |
| 归档导入 | `.rar/.rar5/.bz2` 等（7-Zip-JBinding） | `w8e.c()` 尝试 `ArchiveFormat.RAR5`→`RAR`；`s0f` 处理 `BZIP2` 单文件 |

> 主格式是 **EPUB**（读写双向），**TXT** 作为导入源（零散文本），**RAR/7z 系归档**作为打包书源容器。未见 PDF/MOBI/AZW3 专用解析器（无对应原生库/字符串），说明重点不在这些格式。

---

## 4. 存储模型

### 4.1 目录布局（`hqc.java`）

```java
// hqc: 每用户(uid)一个根，filesDir 与 cacheDir 两套
e("books", uid)  →  <filesDir>/<uid>/books        // 书库根
d(hqc)           →  <filesDir>/<uid>/fonts        // 字体目录
b(uid)           →  e("books", uid)
a()              →  <cacheDir>
```

每本书：`<filesDir>/<uid>/books/<bookUuid>/`
其中 `<bookUuid>` 形如 `"<bookId>-<md5>"`（`cqe.c` 的 `[0-9]+-[a-f0-9]{32}` 校验）。

**每本书目录的内容**（来自 `d29`、`oj`、`cqe`、`td6` 的读取路径）：

```
<uid>/books/<bookUuid>/
├── mimetype                     # "application/epub+zip"
├── META-INF/
│   ├── container.xml            # 指向 OEBPS/content.opf
│   └── .font-obfuscated         # 内容 "true"/"false"：是否有字体混淆
├── OEBPS/
│   ├── content.opf              # 元数据 + manifest + spine
│   ├── toc.ncx / nav.xhtml      # 目录
│   ├── chapterN.html ...        # 正文
│   ├── style.css
│   └── (fonts / images ...)
├── bookmarks                    # 书签/批注 JSON（b48.j 读取）
├── cover                        # 封面文件（可选）
└── banner                       # 横幅（可选）
```

> 云备份/同步时，正是把这四项打包：`book.epub / cover / banner / bookmarks`（`cqe.c` 白名单 + `fb0` 组装）。

### 4.2 Room 数据库（`AppDatabase` / `cn9.java`）

核心表（足以还原「文件↔数据库」映射）：

- `books`：`uuid, uid, title, author, cover, size, uri, group, cfi_version, embedded_fonts, epubcfi, chapter, progress, total, listening_total, finished, pinned_at, cloud_id, backup_type/id/code, publisher, content_downloaded`
- `book_item_ref`：`book_id, index, spine_index, id_ref, href, properties, size` → **EPUB manifest/spine 条目缓存**
- `book_chapter`：`book_id, play_order, title, href, anchor, epubcfi, parent_order` → **目录/章节（含 CFI）**
- `book_sync_state`：`epub_dirty/cover_dirty/bookmarks_dirty, *_revision, epub_sha256/cover_source_sha256/bookmarks_sha256` → **文件版本与内容哈希（增量同步用）**
- `marks`：`book_id, chapter, kind, start_cfi, end_cfi, quote, note, style, color` → **批注基于 CFI 定位**
- `book_reading` / `reading_sessions` / `users`：阅读时长、会话、账号

---

## 5. 导入流水线

### 5.1 外部文件打开（Intent）

`MainActivity.l(Intent)`：

```java
Uri data = intent.getData();                  // ACTION_VIEW
String scheme = data.getScheme().toLowerCase(); // content / file
String uri = data.toString();
... 去重缓存 B ...
zm9.N(e, vf2.c, null, new jf(this, uri, ..., (byte)9), 2); // 协程进入导入
```

即外部 `content://`/`file://` 的 epub/txt 被接管并进入导入流程。

### 5.2 选择器与 SAF 目录扫描

`e12`（Function1 多路分发）case 2：

```java
l88 file = (l88) obj;                 // FileKit 平台文件
String uri = iwe.m(file);
contentResolver.takePersistableUriPermission(Uri.parse(uri), 1); // 保读权限
so4.i(new jn4(uri, m0f.g(uri)));      // jn4 = SetAutoScanDirectory(uri,label)
```

- **单文件选择** → 直接导入。
- **目录选择** → `SetAutoScanDirectory`：递归扫目录，批量识别 epub/txt/归档入库（`jn4` 名称即「设置自动扫描目录」）。

### 5.3 归档解包（7-Zip-JBinding）

`w8e.c(randomAccessFile, inStream, password)`：

```java
for (ArchiveFormat f : {RAR5, RAR}) {
    try { return SevenZip.openInArchive(f, stream); }
    catch (...) { return SevenZip.openInArchive(f, stream, password); }
}
```

`s0f`：`ArchiveFormat.BZIP2` 单文件解压（`getNumberOfItems()==1`）。
→ 说明「导入一个压缩包 = 解包出里面的书文件再走后续流程」。EPUB 本身是 zip，由内置解包逻辑（见 5.4）展开。

### 5.4 EPUB 解包与归一化（`b48.o` / `tm7.f`）

`b48.o(source, destDir, onProgress)` 的语义（从反编译伪码还原）：

1. `pye.i(fs, source)` 列出所有条目，逐条拷贝到 `destDir`（`fs.i(src, dst)`，失败则流式 copy）；
2. 去掉 `__MACOSX`（`d(dest/__MACOSX)`）；
3. 若 `dest/META-INF/container.xml` 不存在 → **扫描顶层唯一目录**，若其中含 `META-INF/container.xml` 说明是「单层包裹」，调用 `h(wrapper, dest)` **把包裹目录内容上提扁平化**；
4. 再次清 `__MACOSX`。

`tm7.f()` 是同一套归一化逻辑的旧库迁移版，日志字符串 `OldDatabaseMigration: normalize wrapper root=...`、`flatten wrapper failed ...` 佐证。

> 目的：把各种打包不规范的 epub（`a.epub` 里再套一层文件夹、macOS 压包垃圾）统一成「根目录就是真书根」的结构，后续按固定路径读取，鲁棒性优先。

### 5.5 TXT → EPUB 转换（`ddc` = `TxtProcessor`）

这是「TXT 阅读」的核心——**不直接按 TXT 渲染，而是先转成 EPUB**。

**(a) 编码探测**（`ddc.e(name, bytes)`）：

```java
// 1) UTF-16 BOM (FF FE / FE FF)
if (b[0]==-1 && b[1]==-2 || b[0]==-2 && b[1]==-1)
    return new String(b, UTF_16) 去 BOM;  // 失败 → null
// 2) 先试 UTF-8
String s = decodeUtf8(b);
if (s == null)              → fallback GBK（再失败 → UTF-8 默认）
if (s 含 U+FFFD 替换字符)    → fallback GBK
return 去 BOM(s);
```

日志：`TxtProcessor: UTF-16 BOM detected`、`UTF-8 decode failed, fallback to GBK`、`UTF-8 replacement chars detected, fallback to GBK`。
→ 中文 TXT 典型的「UTF‑8/GBK 自动识别」策略。

**(b) 章节识别正则**（`ddc` 静态段，节选）：

```
第[0-9〇一二三四五六七八九十百千零两]+[部卷集册]
第[数字]+章 / 第[数字]+回 / 第[数字]+节 / 第[数字]+话 / 第[数字]+期
卷[一二三...]  序章|前言|最终章|大结局|番外|后记
^\d+\.  / ^\d+\s  / 【\d+】  / ===...===  ...
```

`cdc.s()` 对纯文本按这些正则打分行、做「卷/章」层级聚类，生成 `List<ycc>(title, lines, isVolume)`。

**(c) 分片与打包**（`ddc.j` + `cdc.s`）：

- 单段超过 `196608` 字符（192 KiB）会按 **UTF‑16 代理对边界**安全切分，再按 192KB 装箱、10 段一组编成「第N部分」；
- 生成 EPUB 骨架并写入：
  - `ddc.a()` 写 `style.css`
  - `ddc.b()` 写 `META-INF/container.xml`（`full-path="OEBPS/content.opf"`）
  - `ddc.c()` 写 `OEBPS/content.opf`（`dc:identifier urn:uuid:`, `dc:creator`, `dc:language zh-CN`, `dc:title`, manifest `chapterN.html`, spine）
  - `ddc.d()` 写 `toc.ncx`（navMap/navPoint）
  - `cdc.s()` 写 `mimetype=application/epub+zip`，建 `META-INF/`、`OEBPS/` 目录，`chapterN.html` 由 `ura` 协程产出

→ **TXT 导入 = 编码识别 + 自动分章 + 生成标准 EPUB 目录**（这也是为什么 `books` 里 TXT 书与 EPUB 书结构一致）。

---

## 6. EPUB 解析细节

- **HTML/XHTML 解析用 jsoup**：`b48.i()`/`b48.k()` 用 `fr4`(Parser)+`vp4/h5d`(ParseSettings) 解析字符串为 `xr2`(Document)，`b48.k` 设 `na3.xhtml` 类型。用于提取正文/标题/摘要/图片。
- **媒体类型白名单**：`rc3` = `{xhtml, html, htm, css, svg, xml, ncx, opf, smil}`。
- **目录解析**：`cl0`/`tse`/`x02` 判定 `nav.xhtml`/`nav.html`/`toc.ncx`，把 navPoint/叶节点解析为章节树（未压缩 epub 导航、EPUB2 ncx、EPUB3 nav 双支持）。
- **元数据**：`due`/`mde`/`owe`/`wfe` 解析 OPF 的 `dc:*` 与 `opf:role/file-as/event/scheme`（作者、译者、日期等）。
- **封面/图片读取**：`b48.a()` 读文件字节；**>200 KB 的图片**（jpg/jpeg/png/webp/heic/heif）会走 `ekd.g(path, 204800)` **降采样到 200KB 内**再返回（列表/封面缩略）。`go0` 取封面字节。
- **路径解析**：`tm7.g(href, base)` 把相对资源解析成 `file://` 绝对路径（也放行 http/https/content）。
- **OPF/manifest/相关缓存**：解析结果落 `book_item_ref`（spine 索引、href、properties、size）与 `book_chapter`（含 `epubcfi`）。

---

## 7. 字体处理（混淆 + 子集化）

- **混淆标记**：阅读页初始化时读 `books/<bookUuid>/META-INF/.font-obfuscated`，内容 `equalsIgnoreCase("true")` 才视为「字体被混淆」（`d29.java:448`、`oj.java`）。对应 EPUB 规范里 IDPF/Adobe 的 `.font-obfuscated`（对嵌入字体做 XOR/哈希混淆）。
- **子集化**：`app.zhendong.reamicro.arch.epub.FontSubsetBridge`：

```java
static { System.loadLibrary("reamicro_font_subset"); }
public final byte[] subset(byte[] font, byte[] characters); // 原生实现
```

- **压缩报告**：`EpubCompactionReport` 字段含 `subsetFonts`、`fontSubsetMillis`（`ic3.java`/`kc3.java`），说明这是「EPUB 瘦身」流水线的一环：**只保留正文实际用到的字形，减小嵌入字体体积**。
- 用户自定义字体/下载字体放在 `filesDir/<uid>/fonts/`（`hqc.d`）。

---

## 8. 阅读渲染引擎（QuickJS 虚拟分页 + Compose）

从多处的类型描述符可还原：

```
org/epub/html/EpubCFI                      // EPUB CFI（Content Fragment Identifier）
org.epub.html.EpubCFI.StepReference / IDAssertion / CharacterOffset / SideBias
org.epub.html.ImagePageMode / ImagePlaceholder
app.zhendong.reamicro.data.epub.EpubPage    // (document, start, end, summary)
```

阅读分页接口（`z0f.java` 通过方法引用桥接）：

```
getVirtualPage(I) -> EpubPage
isVirtualPageReady(I) -> boolean
loadAroundVirtualPage(I)
awaitVirtualPage(I)
findVirtualPageForCfi(org.epub.html.EpubCFI) -> 页索引
```

Compose 侧配套类型：

```
ReaderPagerDeps(findVirtualPageForCfi, loadAround, awaitPage)
ReaderPagerState(initialPage, totalVirtualPages, pagerMinPage)
SwipePagerDeps(getVirtualPage, isPageReady)
StaticPager / ReaderPagerState / MarginEditor / ReaderReadAloudOverlay
```

**结论**：EPUB 的 XHTML+CSS 布局、按屏幕尺寸切「虚拟页」、CFI↔页码映射，跑在 **QuickJS 里的 `org.epub.html` 引擎**（epub.js 风格的 CFI/分页模型），Compose 只负责按 `EpubPage.start/end` 把文本/图片画到画布并做左右翻页。进度/位置用 **EPUB CFI** 持久化（`books.epubcfi`、`marks.start_cfi/end_cfi`），跨设备稳定定位。

---

## 9. 导出 / 备份 / 云同步

- **EPUB 写入器**：`ch9.q()/D()`（经协程 `sh4`）以 `application/epub+zip` 把书目录/字节写成标准 epub 文件；`ns7` 负责生成/更新 OPF（metadata + manifest + 各图片/jpg/png/webp 的字节尺寸），`ddc` 亦提供 OPF/NCX/CSS 模板，`cp0` 等为实体。
- **备份四件套**（`cqe.c` + `fb0`）：

```
<备份根>/<书名>/<hash>/{book.epub | cover | banner | bookmarks}
```

- **增量同步**：`book_sync_state` 用 `epub_dirty/cover_dirty/bookmarks_dirty` + `*_revision` + **`epub_sha256/cover_source_sha256/bookmarks_sha256`** 判断是否需要重传；`b48.f()` 提供文件 MD5（用于 raw_uuid/封面 hash）、`ape` 提供 SHA‑256 流式计算。
- 即：**本地是「目录树」，云端是「重新打包的 book.epub + 散件 + 哈希」**，两者可互转。

---

## 10. 维护/压缩（资源治理）

从 `qt1` 的入口与 `w1f`/`z0f`/`v8e` 可见三类维护操作：

- **图片压缩**：`w1f.a(wke.h(), "图片压缩", ...)`
- **字体精简（子集化）**：`z0f.e()` / `FontSubsetBridge.subset`
- **资源清理**：`v8e.d()`（清理无用资源/缓存），配合 `b48.m()` 递归统计书目录大小 `td6`

`EpubCompactionReport`（version、subsetFonts、fontSubsetMillis…）是这些操作的结果报告。

---

## 11. 关键类/方法索引（反编译产物）

> 路径相对 `_apk_work/src/sources/`

| 功能 | 类/方法 | 文件 |
|---|---|---|
| 应用入口 / intent 接管 | `MainActivity.l/m` | `app/zhendong/reamicro/MainActivity.java` |
| TXT 编码/分章/EPUB 模板 | `ddc.e/j/a/b/c/d` | `defpackage/ddc.java` |
| TXT→EPUB 协程主流程 | `cdc.s` | `defpackage/cdc.java` |
| EPUB 解包 + 归一化 | `b48.o/h/d` | `defpackage/b48.java` |
| 旧库 EPUB 归一化 | `tm7.e/f/g/c` | `defpackage/tm7.java` |
| jsoup 解析 XHTML | `b48.i/k` | `defpackage/b48.java` |
| 图片 >200KB 降采样 | `b48.a` | `defpackage/b48.java` |
| 目录布局 | `hqc.e/c/d` | `defpackage/hqc.java` |
| 归档解包(RAR/BZ2) | `w8e.c`, `s0f` | `defpackage/w8e.java`, `defpackage/s0f.java` |
| 文件选择/SAF 目录扫描 | `e12`(case2), `jn4` | `defpackage/e12.java`, `defpackage/jn4.java` |
| OPF 写入/元数据 | `ns7.b`, `ddc.c` | `defpackage/ns7.java`, `defpackage/ddc.java` |
| EPUB 写出(application/epub+zip) | `ch9.q/D`, `sh4` | `defpackage/ch9.java`, `defpackage/sh4.java` |
| 备份路径白名单 | `cqe.c` | `defpackage/cqe.java` |
| 字体子集化桥 | `FontSubsetBridge.subset` | `app/zhendong/reamicro/arch/epub/FontSubsetBridge.java` |
| 压缩报告 | `EpubCompactionReport` | `defpackage/ic3.java`,`kc3.java` |
| 虚拟分页/CFI | `z0f`(getVirtualPage…), `EpubPage`, `ReaderReturnPosition` | `defpackage/z0f.java`,`pd3.java`,`b29.java` |
| 阅读 UI(Compose) | `d29`(阅读页), `lz8`/`nz8`/`zib`(Pager) | `defpackage/d29.java` 等 |
| Room 表结构 | `AppDatabase_Impl` / `cn9` | `app/zhendong/reamicro/data/db/AppDatabase_Impl.java`, `defpackage/cn9.java` |
| 媒体类型白名单 | `rc3` | `defpackage/rc3.java` |

---

## 12. 复现步骤（本机已执行）

```powershell
# 1) 解出 dex/manifest
#    （用 System.IO.Compression 或 unzip）
# 2) jadx 全量反编译（本机放在 _apk_work/jadx）
$env:JAVA_OPTS='-Xmx6g'
._apk_work\jadx\bin\jadx.bat --no-res -j 8 -d _apk_work\src RM2.3.5B3.APK
# 3) 关键文件检索
#    grep -rn "TxtProcessor\|container.xml\|\.font-obfuscated\|EpubCFI" _apk_work/src/sources
```

反编译共 10,339 个类，109 个有告警；少数 `Method not decompiled` 的方法（如 `cdc.s`、`tm7.c/d`、`b48.h`）已结合**方法内伪码 + 字符串 + 调用关系**还原语义，结论不依赖单一方法体。

---

## 13. 置信度与未决点

- **高置信**：EPUB 目录化存储、TXT→EPUB 转换（编码/分章/模板）、EPUB 解包归一化、Okio 文件抽象、Room 表结构、备份四件套、字体子集化、虚拟分页接口、intent/SAF 入口——均有明确类/字符串/路径证据。
- **中置信**：字体「反混淆」具体算法（仅见 `.font-obfuscated` 标记与加载路径，具体 XOR/哈希解码可能在 `org.epub.html` 引擎或原生子集库内）；QuickJS 承担的是「EPUB 渲染分页」还是「书源脚本」之一，或二者兼有（证书：`QuickJsHttpRequest` 说明脚本可发 HTTP，`getVirtualPage` 方法引用说明渲染也走同一引擎桥）。
- **受限**：R8 强混淆导致 UI/仓库层类名不可读，个别协程方法体 jadx 未展开，故导入「新书」最外层调用链（谁调用 `b48.o`）只能按语义归并，但不影响对「处理方式」的判断。
