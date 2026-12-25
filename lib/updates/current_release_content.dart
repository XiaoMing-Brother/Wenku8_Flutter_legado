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
const _glyphFlight =
    '新增「字落成页」，可在阅读设置的「章节入场」中开启。从详情页开始或继续阅读时，封面化作墨尘，逐行落成正文。轻触可跳过，返回详情时文字收回封面。默认关闭，开启「减少动画」时直接显示正文。';
const _directRead = '从发现页直接阅读时，未读书打开第一章，已读书接着上次的位置读。优化了分页完成前退出、连续返回和加载缓慢时的交互。';
const _readerTools = '阅读器新增定时护眼、关键词与正则高亮、自定义选文菜单。选中文字即可查找全书，「米纸」主题换上了新的夜间背景。';
const _chapterTasks = '阅读页「更多」支持重载本章、按范围刷新或下载章节，也可单独为当前章换源，保留整本书的来源和目录。';
const _localImport =
    '本地导入支持 CBZ、UMD 和多图合成漫画，PDF 可选图文、原版或文字重排。改进 EPUB 多级目录识别，TXT 重新解析目录前可预览，解析后迁移进度、书签和划线。';
const _shelfImport =
    '从 Legado 备份导入的本地书目可逐本关联文件，迁移阅读进度、置顶状态和分类。再次打开书架时恢复上次选中的分类。';
const _sourceChecks =
    '书源校验提供快速、标准和深度三种模式。关闭面板后可在应用内继续校验，支持重试异常项、展开最近五次记录和调试书源草稿。';
const _layout = '统一书架、书源和规则列表的标题与副信息样式。阅读、听书和词典面板可在同一弹层内进入二级选项并返回。';
const _changes = [
  _glyphFlight,
  _directRead,
  _readerTools,
  _chapterTasks,
  _localImport,
  _shelfImport,
  _sourceChecks,
  _layout,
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

- $_glyphFlight
- $_directRead
- $_readerTools
- $_chapterTasks
- $_localImport
- $_shelfImport
- $_sourceChecks
- $_layout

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
