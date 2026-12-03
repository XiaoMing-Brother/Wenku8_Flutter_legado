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
const _shelfSelection = '书架新增「整理书目」多选模式，长按任意书籍即可批量移动分类、换源、改标签备注、缓存全部章节或移出书架，移出后可撤销。';
const _bookOverrides = '书籍详情可直接修改书名、作者、简介、备注、自定义标签与正文地址，并可置顶与标记已读，书架支持按标签筛选与阅读记录。';
const _readerConversion = '阅读设置新增简繁显示与标点挤压，正文、章名和目录同步生效，书签与朗读位置保持原文不变。';
const _readerEffects = '正文可加阴影与下划线，标题字号支持跟随正文或固定磅值，夜间可对插图降亮度或反色并限制最大高度。';
const _headerFooter = '页眉页脚六个槽位全部可自定义并带纸面预览，替换净化改按 Legado 正则语义执行。';
const _listening = '听书支持对白单独指定音色，阅读页出现迷你控制条，并新增自动预下载与电子墨水模式。';
const _changes = [
  _shelfSelection,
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
