# 界面皮肤：经典档案 / 极简现代

两套皮肤共用同一套页面结构与交互，只改变视觉。切换入口：**我的 → 设置 → 阅读与外观 → 主题配色 → 界面风格**，偏好保存在 `SharedPreferences` 的 `uiSkin` 键。

## 结构

| 文件 | 职责 |
| --- | --- |
| `lib/ui_skin.dart` | `UiSkin` 枚举、`UiSkinTokens` 主题扩展、`UiSkinStore` 偏好读写 |
| `lib/modern_theme.dart` | 极简现代的 `ThemeData`：中性底色、类型尺度、组件主题 |
| `lib/app_ui.dart` | `novelTheme(skin:)` 入口，共享控件按 `UiSkinTokens` 分支 |
| `lib/archive_design.dart` | 页眉、区块标题、档案编号与角标按皮肤切换 |
| `lib/cover_ambient.dart` | 详情页封面取色与顶部氛围光 |

新增页面不需要判断皮肤：继续使用 `ArchiveFeaturePage`、`ArchiveSection`、`ContentPanel`、`ContentNotice`、`GlassIconButton`、`GlassTextButton`、`ArchiveSegmentedControl`、`ArchiveFilterChip`、`AppSearchField`，皮肤差异由这些共享组件统一处理。

## 设计令牌

| 令牌 | 经典档案 | 极简现代 |
| --- | --- | --- |
| 卡片圆角 | 4 | 16 |
| 控件圆角 | 6 | 14 |
| 弹层圆角 | 28 | 28 |
| 卡片描边 | `outlineVariant` 0.7 | 浅色无描边；深色 6% 白描边 |
| 卡片阴影 | 无 | 浅色双层柔影；深色无 |
| 区块标题 | 18 / w700 + 编号 + 分隔线 | 16 / w600，无编号 |
| 页眉副标题 | `AREA / PAGE` 等宽编号 | 隐藏 |
| 卡片角标 | 绘制 | 不绘制 |
| 玻璃材质 | 背景采样 + 模糊 | 实色面板（blur 0 / opacity 1） |

极简现代的浅色底色 `#F5F6F8`、卡片 `#FFFFFF`；深色底色 `#0C0E12`、卡片 `#15181E`、浮层 `#232830`。主色默认取墨绿种子 `#5B7A6D`，用户选择「系统取色 / 自选配色」时沿用其配色方案。

## 约束

- 页面与控件不得硬编码圆角、描边和标题字号，取 `UiSkinTokens.of(context)`。
- 皮肤只影响视觉，不改页面层级、间距节奏（`14` 行距、`featurePadding`）与交互语义。
- 阅读器内部配色属于 `reader_appearance.dart`，与皮肤独立。
- 新增破坏性操作仍走 `confirmNovelAction`，皮肤不改变确认流程。

## 筛选与段选择

- 少量互斥选项（站点、排行榜/分类书库切换）用 `ArchiveSegmentedControl`：极简皮肤是
  单层底槽 `surfaceContainerHigh` + 白色滑动选中块，经典档案回退为一排玻璃胶囊。
- 榜单、分类、频道这类可横向滚动的筛选项用 `ArchiveFilterChip`：未选中只有文字，
  选中才出现 10% 主色淡底，避免整页都是实心胶囊。
- 筛选行统一「左侧 30 px 小标签 + 右侧横向滚动内容」，标签用 11.5 / `onSurfaceVariant`，
  参考 `lib/discovery_rankings.dart` 的 `_filterRow`。
- 动作型按钮（加载更多、重试、删除确认）继续用 `GlassTextButton`，不要用筛选标签代替。

## 页眉

- 极简皮肤的二级页面页眉是透明的：`GlassHeaderLayout` 把滚动内容裁在页眉下沿，
  页眉只保留返回与操作按钮，不再铺实色底板。这样详情页的封面氛围光可以连续穿过
  顶部，也不会出现「白色横带」或文字穿透。
- 首页标签页仍使用 `FrostedHeader(opaque: true)` 的实色页眉。
- 详情页在极简皮肤下不再重复页眉书名，首屏由大标题承担标题层级。

## 封面氛围光

- 详情页（`DetailPage`）在极简皮肤下用 `CoverAmbientGlow` 生成顶部光斑：封面
  缩略到 24 px、4 bit 分桶，按「占比 × 饱和度」取主色与次色，跳过近黑近白像素。
- 主色向页面底色混合 70%（深色 56%），铺两层铺满整页的径向渐变，避免在卡片或
  分栏边缘留下矩形硬边；取色完成前完全透明，完成后 520 ms 淡入。
- 取色结果按封面地址缓存；封面未缓存或断网时静默保持页面原底色。
