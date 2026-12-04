import 'release_notices.dart';

class ReleaseSection {
  const ReleaseSection(this.title, this.items);
  final String title;
  final List<String> items;
}

const releaseFreeNotice = '**本项目完全免费，请勿购买所谓付费版、激活码或解锁服务。**';
const releaseProjectNotice =
    '本项目为第三方阅读客户端，不运营在线书库、不自行发布小说资源。在线内容来自你启用的书源，本地书籍由你自行导入，安装包不附带小说文件或书源。';
const releaseRightsNotice =
    '小说、封面和插图归各自权利人所有。请仅使用有权访问的内容，遵守来源网站规则，不得绕过访问限制、破解 DRM，或未经许可传播、出售内容。';
const releaseMaintenanceNotice =
    '后续版本通过当前仓库的 GitHub Release 发布，可在「关于文库阅读」中检查更新。';
const _shelfSelection =
    '书架的批量管理改为独立的「整理书架」页面：书架只负责浏览与阅读，入口在右上角「更多」菜单里，长按书籍不再进入多选；书架列表与宫格的书目不再带书籍操作菜单，改分类、置顶与移出统一在整理页或书籍详情里完成。整理页可按书名作者搜索、切换整理范围、全选或清空选择，批量移动分类、换源、改标签备注、缓存全部章节、清除缓存或移出书架；移出时可选择保留缓存或连带清除。';
const _reviewImmersive =
    '书源段评网页弹层按沉浸式处理：打开时状态栏与导航栏保持隐藏，不再闪出系统栏；关闭后回到阅读器原来的沉浸状态，控件与翻页手势也不会穿透到正文。';
const _shelfRowDisplay =
    '书架列表可分别开关作者、分类、阅读进度条与章位标签，以及最新章节、字数、最近阅读、未读数和来源；未读的书不再画空进度槽。';
const _reSegment =
    '正文新增自动重新分段：书源截断的行按句末标点黏回，成对引号的对白拆成独立段落，可在阅读设置中关闭。';
const _bookSourceHost =
    '书源脚本按手机上的 Legado MD3 应答包名、版本与设备号，靠识别客户端分支的书源不再被判成非官方客户端；正式 Release 包仍答本应用自己的身份。';
const _searchFallback =
    '换源与搜索在完整书名无结果时，改用去掉标点的书名与逗号前的书名主体重试，最多 3 个关键词；超过 100 个书源时不回退。';
const _replaceRules =
    '净化规则进一步对齐 Legado：`@js:` 替换与标题规则交给原生 Rhino，支持 Java 合法但 Dart 编译不了的表达式，正文开头重复的章节标题会先去除。';
const _inlineReview =
    '正文内嵌段评支持书源的 SVG 气泡与 `showCmt` 系列脚本，识别 `dp:数量`、懒加载图片和 `99+` 计数，点击直接打开书源段评页。';
const _bookOverrides = '书籍详情可直接修改书名、作者、简介、备注、自定义标签与正文地址，并可置顶与标记已读，书架支持按标签筛选与阅读记录。';
const _readerConversion = '阅读设置新增简繁显示与标点挤压，正文、章名和目录同步生效，书签与朗读位置保持原文不变。';
const _readerEffects = '正文可加阴影与下划线，标题字号支持跟随正文或固定磅值，夜间可对插图降亮度或反色并限制最大高度。';
const _headerFooter = '页眉页脚六个槽位全部可自定义并带纸面预览，替换净化改按 Legado 正则语义执行。';
const _listening = '听书支持对白单独指定音色，阅读页出现迷你控制条，并新增自动预下载与电子墨水模式。';
const _changes = [
  _reviewImmersive,
  _shelfSelection,
  _shelfRowDisplay,
  _reSegment,
  _bookSourceHost,
  _searchFallback,
  _replaceRules,
  _inlineReview,
  _bookOverrides,
  _readerConversion,
  _readerEffects,
  _headerFooter,
  _listening,
];
const _androidInstall =
    '**Android**：本版为 arm64-v8a 正式构建，包名仍为 legado.wenku，可直接覆盖同包名的旧版；仍识别旧附件前缀的旧版需手动安装一次。';
const _iosInstall = '**iOS**：本次发布未提供 IPA。';
const _harmonyInstall = '**HarmonyOS**：本次发布未提供 HAP。';
const _backup = '升级、整理存储或同步前，请先备份重要书籍和阅读记录。';
const publicReleaseNotes =
    '''
### 免费使用

$releaseFreeNotice

$releaseProjectNotice

$releaseRightsNotice

### 支持范围

**$currentReleaseSourcePolicy**

### 本次更新

- $_shelfSelection
- $_bookOverrides
- $_readerConversion
- $_readerEffects
- $_headerFooter
- $_listening

### 后续维护

$releaseMaintenanceNotice

### 安装说明

- $_androidInstall
- $_iosInstall
- $_harmonyInstall

$_backup
''';
const currentReleaseNotes = publicReleaseNotes;
const currentReleaseSummary = [
  releaseFreeNotice,
  currentReleaseSourcePolicy,
  ..._changes,
  releaseMaintenanceNotice,
];
const currentReleaseSections = [
  ReleaseSection('本次更新与后续维护', [
    ..._changes,
    releaseMaintenanceNotice,
    _androidInstall,
    _iosInstall,
    _harmonyInstall,
    _backup,
  ]),
];
