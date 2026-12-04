# 书架批量管理改为独立页面

**结论一句话：** 书架页只负责浏览与阅读，多选、搜索、分类、换源、标签、缓存与移出统一搬到
`lib/shelf_batch_page.dart` 的「整理书架」页；书架只保留一个入口（右上角「更多」菜单），长按不再有整理语义，
也不再让浮在列表上方的整理条压住底部空间。

---

## 1. 为什么不再在书架里多选

原来的实现（`_ShelfPageState` 持有 `ShelfSelection`）有三个结构性问题：

| 问题 | 具体表现 |
| --- | --- |
| viewport 被挤占 | 整理态下底部浮起 `ContentPanel` 操作条，列表 `padding` 额外加 `76`，立体书架与列表的可见区域同时缩水；退出整理态又要重建整段 `padding` |
| 手势冲突面变大 | 整理态内每行都要 `AbsorbPointer` + 包一层 `GestureDetector`，行内的玻璃菜单、封面 Hero、点读入口都要在整理态里被吸收，任何新加的行内交互都要记得兼容整理态 |
| 批量动作与个人页耦合 | 「缓存全部章节」要在书架页监听 `OfflineNovelRepository`、维护 `_batchCache` 与 `_batchCacheTick`，进度还得塞进操作条的副标题；切分类时还要 `_selectionScopeChanged` 在帧末退出整理态 |
| 搜索与会话状态纠缠 | 书架搜索框是书架的浏览态搜索，整理时复用同一个 `_query`，导致「整理态退出后搜索词仍在」这类隐式状态 |

独立成页后这些问题全部消失：书架回到「浏览 + 打开」两件事，批量页按自己的节奏管理搜索词、
范围、选择与进度，进出页面天然是明确的边界。

## 2. 新页面结构

`lib/shelf_batch_page.dart`（`ShelfBatchPage` / `openShelfBatch`），外壳与交互全部走既有约定：

- 页面壳：`ArchiveFeaturePage` + `featurePadding(context)`，标题 `整理书架`，副标题 `LIBRARY / BATCH`；
- 页面级操作：右上角 `GlassMenuAnchor` + `GlassIconButton`（`shelf-batch-actions`）；
- 列表：`BookCollectionSliver` + `ContentPanel` 行，行间距 `14`，行内封面 40×56、标题 `w600` 14、
  副信息（作者 / 分类 · 来源 · 已缓存）`fontSize 12`；
- 选择反馈：行尾 `checkmark_circle_fill` / `circle` + `Semantics(selected:)`；
- 底部动作：`GlassPillButton` × 2（`移动到分类` / `移出 N 本书`），
  尺寸走 `glassActionDockGeometry`，滚动区底部留 `geometry.extent + 20`；
- 空态：`ContentNotice`，搜索无结果时给「查看全部书籍」（清搜索 + 回到全部范围）；
- 破坏性操作：`confirmNovelAction`，文案写清「哪些数据会保留」。

### 2.1 选择集

继续用 `ShelfSelection`（模型未改），但语义从「整理态」变成「本页选择」：

- 进入页面即处于选择态（`selectAll(widget.selected)`），点按整行切换；书架不再传预选项，`selected` 留给后续入口使用；
- 切换「整理范围」时清空选择（与 legado `changeGroup → clearSelection` 一致）；
- 搜索词变化不清空，用 `intersect(visible)` 保证动作只作用在可见且仍选中的书上。

### 2.2 整理范围

顶部状态行右侧是「范围 · 全部书籍」玻璃按钮，弹层列出 `organization.enabledCategories`
（全部书籍 / 未读 / 在读 / 已读完 / 未分类 / 自定义分类），**只影响本页可见集**，
不写 `organization.shelfSelected`，因此不会顺手改掉书架当前的分类。

## 3. 书架侧的改动

`lib/pages.dart`：

- 删除 `_selection` / `_selectionCategory` / `_batchCache` 及其监听、`_selectionBar`、`_selectionChrome`、
  `_openSelectionActions`、`_editPickedTags`、`_cachePicked`、`_batchCacheTick`、`_stopBatchCache`、
  `_finishBatchCache`、`_batchCacheLabel`、`_movePickedToCategory`、`_changeSourceForPicked`、
  `_clearPickedCache`、`_removePicked`、`_selectionScopeChanged`、`_selectionBarBottom`（约 500 行）；
- 新增 `openBatch({Set<int> initial})` → `openShelfBatch(...)`，把 `_cacheOnly` 作为 `readableOnly`
  传下去，保证「只显示可离线阅读」的书架里，整理页的可见范围一致；
- 删除 `_selectable`：书架行不再包 `GestureDetector`，长按没有独立语义，和点按一样只打开书籍（`NovelRow` / `BookGridTile` 原有手势不再被覆盖）；
- 顶栏更多菜单入口改名为「批量整理书架」；同时移除「显示与筛选」弹层里重复的同名按钮（两处入口只保留一处）；
- 保留 `_shelfCategoryCounts`（单本书的分类选择仍在用）。

`lib/shelf_batch_page.dart` 承接原来的全部批量动作，并补上两处体验修正：

- 「移出书架」与「移出并清除缓存」拆成两个菜单项，不再先弹一个三级选择菜单再弹确认；
- 缓存进度写在状态行（`缓存 2/5 本 · 章节名`），停止缓存在同一菜单里。

## 4. 入口

| 入口 | 行为 |
| --- | --- |
| 书架顶栏 更多菜单 → 批量整理书架 | 打开整理页，无预选 |
| 书架任意书籍长按 | 等同点按：打开这本书；不进入多选，也不跳整理页 |

## 5. 测试

`test/book_source_metadata/test/shelf_selection_interactions_test.dart` 已按新交互重写：

1. 长按书目既不进入整理、也不打开整理页（`shelf-selection-bar` 不存在）；
2. 页内点按切换、菜单全选 / 清空选择；
3. 宫格长按同样没有整理语义，用菜单进入后可按书名搜索（`共 N 本 · 已选 M 本` 随之变化）；
4. 入口只有顶栏「更多」一处：打开「布局设置」后不再有 `shelf-select-mode` 按钮；
5. 未选中时底部「移出」不可用。

`ShelfSelection` 模型测试（`shelf_selection_test.dart`）、批量落库测试（`shelf_batch_management_test.dart`）
不受影响。

## 6. 后续可做

- 整理页复选后「按阅读状态批量标记已读 / 未读」；
- 若以后恢复「长按带选」的手感，可在整理页做「返回时定位到该本」，避免跳页后失去上下文；
- 整理页支持按「最近阅读 / 最近加入 / 书名」切换排序，目前固定最近加入。
