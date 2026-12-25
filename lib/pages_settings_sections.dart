part of 'pages.dart';

/// 设置页分区：入口卡片、用法/阅读/效果/数据选项与数值设置。
extension _SettingsSections on SettingsPage {
  FeatureEntry _sectionEntry(
    BuildContext context, {
    required String id,
    required String title,
    required String subtitle,
    required String code,
    required IconData icon,
    required List<Widget> Function(BuildContext) options,
  }) => FeatureEntry(
    key: ValueKey('settings-$id-entry'),
    title: title,
    subtitle: subtitle,
    icon: icon,
    showIconBackground: false,
    onTap: () => pushNovelPage<void>(
      context,
      ArchiveFeaturePage(
        key: ValueKey('settings-$id-page'),
        collapseTitle: true,
        title: title,
        code: code,
        child: ActiveListenableBuilder(
          listenable: state.settingsChanges,
          builder: (context) => Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                key: PageStorageKey('settings-$id'),
                padding: featurePadding(context).add(
                  EdgeInsets.only(
                    left: MediaQuery.paddingOf(context).left,
                    right: MediaQuery.paddingOf(context).right,
                  ),
                ),
                children: [
                  if (UiSkinTokens.of(context).modern) ...[
                    ArchiveMasthead(title: title, code: code),
                    const SizedBox(height: 18),
                  ],
                  ...options(context),
                ],
              ),
            ),
          ),
        ),
      ),
      reduceMotion: state.reduceMotion,
      slot: ('settings', id),
    ),
  );

  List<Widget> _usageOptions(BuildContext context) => [
    ContentPanel(
      child: Column(
        children: [
          _toggleSetting(
            context,
            keyName: 'settings-force-portrait',
            icon: CupertinoIcons.lock_rotation,
            title: '强制竖屏',
            description: '仅本 App 固定竖屏，关闭后跟随系统',
            value: state.forcePortrait,
            onChanged: state.setForcePortrait,
          ),
          const Divider(height: 22),
          _toggleSetting(
            context,
            keyName: 'settings-direct-reading',
            icon: CupertinoIcons.book_fill,
            title: '点书直接阅读',
            description: '选择适用页面（可多选），从上次位置继续',
            value: state.directReading,
            onChanged: state.setDirectReading,
          ),
          if (state.directReading)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 36),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final page in ReadingEntry.values)
                    GlassTextButton(
                      key: ValueKey('settings-direct-reading-${page.name}'),
                      selected: state.directReadingOn(page),
                      onPressed: () => _savePreference(
                        context,
                        () => state.setDirectReadingPages({
                          ...state.directReadingPages.where((p) => p != page),
                          if (!state.directReadingOn(page)) page,
                        }),
                      ),
                      child: AppText(page.label),
                    ),
                ],
              ),
            ),
          const Divider(height: 22),
          GlassSettingMenu<AppStartPage>(
            key: const ValueKey('settings-start-page'),
            icon: CupertinoIcons.house,
            label: '启动页面',
            value: state.startPage,
            options: {for (final page in AppStartPage.values) page: page.label},
            reduceMotion: state.reduceMotion,
            onChanged: (page) =>
                _savePreference(context, () => state.setStartPage(page)),
          ),
          const Divider(height: 22),
          _toggleSetting(
            context,
            keyName: 'settings-calligraphy-splash',
            icon: CupertinoIcons.paintbrush,
            title: '启动书法欢迎屏',
            description: '冷启动进入主界面时显示纸纹书法开屏',
            value: state.calligraphySplashEnabled,
            onChanged: state.setCalligraphySplashEnabled,
          ),
          const Divider(height: 22),
          _toggleSetting(
            context,
            keyName: 'settings-open-recent-on-launch',
            icon: CupertinoIcons.clock,
            title: '启动时继续阅读',
            description: '打开应用后进入最近读过的书',
            value: state.openRecentOnLaunch,
            onChanged: state.setOpenRecentOnLaunch,
          ),
          const Divider(height: 22),
          _toggleSetting(
            context,
            keyName: 'settings-adapt-offline',
            icon: CupertinoIcons.wifi_slash,
            title: '离线适配',
            description: '断网后隐藏发现，书架保留已缓存的收藏和本地书籍',
            value: state.adaptWhenOffline,
            onChanged: (value) =>
                state.setNavigationMode(adaptWhenOffline: value),
          ),
          const Divider(height: 22),
          _toggleSetting(
            context,
            keyName: 'settings-local-reader-mode',
            icon: CupertinoIcons.book,
            title: '阅读器模式',
            description: '只显示离线可读的书架和我的',
            value: state.localReaderMode,
            onChanged: (value) =>
                state.setNavigationMode(localReaderMode: value),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _readingOptions(BuildContext context) => [
    FeatureEntry(
      key: const ValueKey('settings-reading-moments'),
      title: '阅读纪念',
      subtitle: '纪念风格、阅读里程碑与书页终点',
      icon: CupertinoIcons.sparkles,
      showIconBackground: false,
      onTap: () => pushNovelPage<void>(
        context,
        ReadingMomentsSettingsPage(state: state),
        reduceMotion: state.reduceMotion,
        slot: ('settings', 'reading-moments'),
      ),
    ),
    const SizedBox(height: 14),
    ContentPanel(
      child: Column(
        children: [
          _appearanceSetting(context),
          const Divider(height: 22),
          JellyTapSurface(
            key: const ValueKey('settings-palette'),
            onTap: () => pushNovelPage<void>(
              context,
              PaletteSettingsPage(state: state),
              reduceMotion: state.effectiveReduceMotion,
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  ArchiveIcon(CupertinoIcons.paintbrush, size: 21),
                  SizedBox(width: 12),
                  Expanded(child: _SettingTitle('主题配色')),
                  ArchiveIcon(CupertinoIcons.chevron_forward, size: 14),
                ],
              ),
            ),
          ),
          const Divider(height: 22),
          LanguageSettingMenu(
            key: const ValueKey('settings-language'),
            state: state,
          ),
          const Divider(height: 22),
          JellyTapSurface(
            key: const ValueKey('settings-fonts'),
            onTap: () => pushNovelPage<void>(
              context,
              FontSettingsPage(state: state),
              reduceMotion: state.reduceMotion,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const ArchiveIcon(CupertinoIcons.textformat, size: 21),
                  const SizedBox(width: 12),
                  Expanded(child: _SettingTitle('字体')),
                  const SizedBox(width: 8),
                  const ArchiveIcon(CupertinoIcons.chevron_forward, size: 14),
                ],
              ),
            ),
          ),
          const Divider(height: 22),
          JellyTapSurface(
            key: const ValueKey('settings-dictionaries'),
            onTap: () => showDictionaryManagementSheet(
              context: context,
              reduceMotion: state.reduceMotion,
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  ArchiveIcon(CupertinoIcons.book, size: 21),
                  SizedBox(width: 12),
                  Expanded(child: _SettingTitle('离线词典')),
                  ArchiveIcon(CupertinoIcons.chevron_forward, size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    if (LocalPlatform.listening) ...[
      if (ListeningScope.maybeOf(context) case final listening?)
        if (listening.customSpeech case final settings?) ...[
          const SizedBox(height: 14),
          FeatureEntry(
            title: '自定义语音接口',
            subtitle: 'Microsoft SSML 兼容服务',
            icon: CupertinoIcons.waveform,
            showIconBackground: false,
            onTap: () => pushNovelPage<void>(
              context,
              CustomSpeechPage(settings: settings, controller: listening),
              reduceMotion: state.reduceMotion,
            ),
          ),
        ],
    ],
  ];

  List<Widget> _effectsOptions(BuildContext context) => [
    sectionHeader(context, '显示流畅度', '', code: 'SYSTEM / PERFORMANCE'),
    const SizedBox(height: 14),
    const FrameRateOptions(),
    const SizedBox(height: 14),
    ContentPanel(
      key: const ValueKey('settings-performance'),
      onTap: () => pushNovelPage<void>(
        context,
        LowPerformancePage(state: state),
        reduceMotion: state.reduceMotion,
      ),
      child: const Row(
        children: [
          ArchiveIcon(CupertinoIcons.speedometer, size: 21),
          SizedBox(width: 12),
          Expanded(child: _SettingTitle('低性能设备模式')),
          ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
        ],
      ),
    ),
    const SizedBox(height: 24),
    sectionHeader(context, '视觉效果', '玻璃外观 · 实时预览', code: 'SYSTEM / APPEARANCE'),
    const SizedBox(height: 14),
    ContentPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReaderValueSlider(
            sliderKey: const ValueKey('glass-blur-slider'),
            label: '模糊度',
            value: state.glassBlur,
            min: 0,
            max: 24,
            divisions: 24,
            format: (value) => '${value.round()} px',
            onPreview: (value) => state.setGlassBlur(value, persist: false),
            onCommitted: (value) => state.setGlassBlur(value),
            stepper: true,
          ),
          const SizedBox(height: 8),
          ReaderValueSlider(
            sliderKey: const ValueKey('glass-opacity-slider'),
            label: '不透明度',
            value: state.glassOpacity,
            min: 0,
            max: 1,
            divisions: 100,
            format: (value) => '${(value * 100).round()}%',
            onPreview: (value) => state.setGlassOpacity(value, persist: false),
            onCommitted: (value) => state.setGlassOpacity(value),
            stepper: true,
          ),
          GlassTextButton(
            onPressed: () async {
              await state.setGlassBlur(8);
              await state.setGlassOpacity(.87);
            },
            child: const AppText('恢复默认'),
          ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    sectionHeader(context, '交互动效', '', code: 'SYSTEM / MOTION'),
    const SizedBox(height: 14),
    ContentPanel(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ArchiveIcon(
                  CupertinoIcons.circle_grid_3x3,
                  color: Theme.of(context).colorScheme.primary,
                  size: 21,
                ),
                const SizedBox(width: 12),
                const Expanded(child: _SettingTitle('减少动态效果')),
                AppControls.toggle(
                  context,
                  value: state.reduceMotion,
                  onChanged: (value) => _savePreference(
                    context,
                    () => state.setReduceMotion(value),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    sectionHeader(context, '触感反馈', '', code: 'SYSTEM / HAPTICS'),
    const SizedBox(height: 14),
    ContentPanel(
      key: const ValueKey('settings-haptics'),
      onTap: () => pushNovelPage<void>(
        context,
        HapticSettingsPage(state: state),
        reduceMotion: state.reduceMotion,
      ),
      child: Row(
        children: [
          const ArchiveIcon(CupertinoIcons.waveform, size: 21),
          const SizedBox(width: 12),
          const Expanded(child: _SettingTitle('振动反馈')),
          AppText(
            state.haptics.enabled ? '已开启' : '已关闭',
            style: UiSkinTokens.of(context).modern
                ? ModernTypography.settingValue
                : null,
          ),
          const SizedBox(width: 10),
          const ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
        ],
      ),
    ),
  ];

  List<Widget> _dataOptions(BuildContext context) => [
    if (repository case final NovelRepository source) ...[
      sectionHeader(context, '阅读记录', '', code: 'SYSTEM / READING LOG'),
      const SizedBox(height: 14),
      ContentPanel(
        onTap: () => openReadingHistory(context, state, source),
        child: const Row(
          children: [
            ArchiveIcon(CupertinoIcons.clock, size: 21),
            SizedBox(width: 12),
            Expanded(child: _SettingTitle('阅读历史')),
            ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
          ],
        ),
      ),
      const SizedBox(height: 24),
    ],
    if (repository case final OfflineNovelRepository offline) ...[
      sectionHeader(context, '离线阅读', '', code: 'SYSTEM / OFFLINE'),
      const SizedBox(height: 14),
      ContentPanel(
        onTap: () => pushNovelPage<void>(
          context,
          OfflineCachePage(
            repository: offline,
            reduceMotion: state.reduceMotion,
            onOpen: (pageContext, novel) =>
                openDetail(pageContext, novel, state, offline, fromCache: true),
          ),
          reduceMotion: state.reduceMotion,
        ),
        child: const Row(
          children: [
            ArchiveIcon(CupertinoIcons.cloud_download, size: 21),
            SizedBox(width: 12),
            Expanded(child: _SettingTitle('缓存管理')),
            ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
          ],
        ),
      ),
      const SizedBox(height: 24),
    ],
    sectionHeader(context, '备份与清理', '', code: 'SYSTEM / STORAGE'),
    const SizedBox(height: 14),
    ContentPanel(
      key: const ValueKey('settings-backup'),
      onTap: () => pushNovelPage<void>(
        context,
        LibraryBackupPage(state: state, repository: repository),
        reduceMotion: state.reduceMotion,
      ),
      child: const Row(
        children: [
          ArchiveIcon(CupertinoIcons.folder, size: 21),
          SizedBox(width: 12),
          Expanded(child: _SettingTitle('备份与恢复')),
          ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
        ],
      ),
    ),
    if (LocalPlatform.android) ...[
      const SizedBox(height: 14),
      FeatureEntry(
        title: '清理插图缓存',
        icon: CupertinoIcons.photo,
        showIconBackground: false,
        subtitle: '清除本机暂存的插图，不影响书架、正文缓存和阅读记录',
        onTap: () async {
          if (!await confirmNovelAction(
            context,
            title: '删除插图缓存？',
            message: '本机暂存的插图会从内存中移除，正文缓存和阅读记录仍保留。',
            destructive: true,
            confirmLabel: '删除插图缓存',
            reduceMotion: state.reduceMotion,
          )) {
            return;
          }
          try {
            ReaderIllustrationCache.shared.clearMemory();
            if (context.mounted) showNovelFeedback(context, '插图暂存已清理');
          } catch (_) {
            if (context.mounted) showNovelFeedback(context, '缓存清理失败，请重试');
          }
        },
      ),
    ],
  ];

  Widget _appearanceSetting(BuildContext context) =>
      GlassSettingMenu<ThemeMode>(
        key: const ValueKey('settings-appearance'),
        icon: CupertinoIcons.moon_stars,
        label: '外观模式',
        value: state.theme,
        options: const {
          ThemeMode.system: '跟随系统',
          ThemeMode.light: '浅色',
          ThemeMode.dark: '深色',
        },
        reduceMotion: state.reduceMotion,
        onChanged: (value) =>
            _savePreference(context, () => state.setTheme(value)),
      );

  Widget _toggleSetting(
    BuildContext context, {
    required String keyName,
    required IconData icon,
    required String title,
    required String description,
    required bool value,
    bool enabled = true,
    required Future<void> Function(bool) onChanged,
  }) => Opacity(
    opacity: enabled ? 1 : .5,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ArchiveIcon(icon, size: 21),
            const SizedBox(width: 12),
            Expanded(child: _SettingTitle(title)),
            const SizedBox(width: 12),
            AppControls.toggle(
              context,
              key: ValueKey(keyName),
              value: value,
              onChanged: enabled
                  ? (value) => _savePreference(context, () => onChanged(value))
                  : null,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 33, top: 4),
          child: AppText(
            description,
            style: TextStyle(
              fontSize: UiSkinTokens.of(context).modern ? 13 : 12,
              height: UiSkinTokens.of(context).modern ? 1.45 : 1.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _savePreference(
    BuildContext context,
    Future<void> Function() save,
  ) async {
    try {
      await save();
    } catch (_) {
      if (context.mounted) showNovelFeedback(context, '设置保存失败，请重试');
    }
  }
}

class _SettingTitle extends StatelessWidget {
  const _SettingTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      AppText(text, style: appListTitleStyle(context));
}

class _SettingsList extends StatefulWidget {
  const _SettingsList({
    required this.state,
    required this.repository,
    required this.children,
  });
  final LibraryState state;
  final NovelRepository? repository;
  final List<Widget> children;

  @override
  State<_SettingsList> createState() => _SettingsListState();
}

class _SettingsListState extends State<_SettingsList> {
  final _query = TextEditingController();
  String _term = '';

  static const _aliases = {
    '使用方式': '强制竖屏 屏幕方向 直接阅读 欢迎屏 书法 阅读器模式 阅读纪念',
    '阅读与外观': '主题 夜间 深色 语言 语音 接口 朗读',
    '性能与动效': '卡顿 流畅度 玻璃 不透明度 模糊度 触感 振动 动画',
    '数据与存储': '清理 插图 离线 下载 迁移 记录',
    '替换净化': '去广告 正则 作用范围 错别字',
    '字典规则': '词典 查词 翻译',
    'TXT 目录规则': '分章 分卷 正则',
    '小组件': '桌面 隐私',
    '导入与目录': '乱码 关联文件 保存方式 复制 分章',
    '书源': '失效 搜不到 排查 登录 调试',
  };

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  static const _help = {
    '导入与目录': (
      'TXT 乱码或分章错误',
      '先选 TXT 编码，再选择文件预览。文字正常后查看章节，必要时选择自定义规则并应用。设置用于之后的导入。',
    ),
    '书源': (
      '搜索不到书',
      '点底栏的＋导入书源，确认已启用。点「校验」检查搜索，未命中时换一个关键词。能搜到但打不开时，用标准校验查看失败阶段。',
    ),
    '替换净化': (
      '清理广告或测试替换',
      '点＋新建规则，输入要清理的文字，替换内容留空。测试时填写书名和来源，本地书填 loc_book。阅读时可在「净化」中暂停单条规则。',
    ),
    'TXT 目录规则': (
      '选择分章规则',
      '启用符合章名格式的规则，再到「导入与目录」选择「规则库自动匹配」。命中数相同时优先使用排序靠前的规则。',
    ),
    '数据与存储': ('迁移阅读数据', '进入「备份与恢复」，选择对应来源的备份文件。导入前先核对数据范围和重名项。'),
    '性能与动效': ('调节动画和玻璃效果', '打开「视觉效果」调整模糊度与不透明度。滑动时预览效果，松手后保存。'),
  };

  Future<void> _showHelp(List<FeatureEntry> entries) async {
    final selected = await showJellySheet<FeatureEntry>(
      context: context,
      reduceMotion: widget.state.reduceMotion,
      size: ArchiveSheetSize.large,
      builder: (sheet) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          const ArchiveSection(title: '使用帮助', code: 'SYSTEM / HELP'),
          const SizedBox(height: 14),
          GlassTextButton(
            fullWidth: true,
            onPressed: () =>
                _showReaderGuide(sheet, widget.state, widget.repository),
            child: const AppText('开始阅读与点按手势'),
          ),
          for (final entry in entries)
            if (_help[entry.title] case final help?) ...[
              const SizedBox(height: 14),
              ContentPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppText(
                      help.$1,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    AppText(
                      help.$2,
                      style: const TextStyle(fontSize: 13, height: 1.6),
                    ),
                    const SizedBox(height: 10),
                    GlassTextButton(
                      fullWidth: true,
                      onPressed: () => Navigator.pop(sheet, entry),
                      child: AppText('前往${entry.title}'),
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
    if (mounted) selected?.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final library = widget.repository == null
        ? null
        : bookSourceLibraryOf(widget.repository!);
    final entries = [
      ...widget.children.whereType<FeatureEntry>(),
      FeatureEntry(
        title: '导入与目录',
        subtitle: 'TXT 编码、目录识别与预览',
        icon: CupertinoIcons.doc,
        showIconBackground: false,
        onTap: () => pushNovelPage<bool>(
          context,
          LocalImportSettingsPage(library: widget.state),
          reduceMotion: widget.state.reduceMotion,
        ),
      ),
      if (library != null)
        FeatureEntry(
          title: '书源',
          subtitle: '导入、管理与校验书源',
          icon: CupertinoIcons.book,
          showIconBackground: false,
          onTap: () => pushNovelPage<void>(
            context,
            BookSourcesPage(library: library),
            reduceMotion: widget.state.reduceMotion,
          ),
        ),
    ];
    final help = FeatureEntry(
      title: '使用帮助',
      subtitle: '书源、TXT 导入、净化与备份常见问题',
      icon: CupertinoIcons.question_circle,
      showIconBackground: false,
      onTap: () => _showHelp(entries),
    );
    final matches = [...entries, help]
        .where(
          (entry) =>
              '${entry.title} ${entry.subtitle ?? ''} ${_aliases[entry.title] ?? ''}'
                  .toLowerCase()
                  .contains(_term),
        )
        .toList();
    final header = widget.children
        .takeWhile((item) => item is! FeatureEntry)
        .length;
    return ListView(
      key: const PageStorageKey('settings'),
      padding: featurePadding(context),
      children: [
        ...widget.children.take(header),
        AppSearchField(
          inputKey: const ValueKey('settings-search'),
          controller: _query,
          hint: '搜索设置，如乱码、广告、备份',
          onChanged: (value) =>
              setState(() => _term = value.trim().toLowerCase()),
        ),
        const SizedBox(height: 14),
        if (_term.isEmpty) ...[
          ...widget.children.skip(header),
          const SizedBox(height: 14),
          help,
        ] else if (matches.isEmpty)
          ContentNotice(
            icon: CupertinoIcons.search,
            title: '没有匹配的设置',
            actionLabel: '清除搜索',
            onRetry: () => setState(() {
              _query.clear();
              _term = '';
            }),
          )
        else
          for (final entry in matches)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: entry),
      ],
    );
  }
}

Future<void> _showReaderGuide(
  BuildContext context,
  LibraryState state,
  NovelRepository? repository,
) async {
  final local = repository is OfflineNovelRepository ? repository.local : null;
  final sources = repository == null ? null : bookSourceLibraryOf(repository);
  final prefs = state.readerPreferences;
  final action = await showJellySheet<String>(
    context: context,
    reduceMotion: state.reduceMotion,
    size: ArchiveSheetSize.large,
    builder: (sheet) => ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        const ArchiveSection(title: '开始阅读', code: 'READER / START'),
        for (final choice in [
          if (local != null) '导入本地书',
          if (sources != null) '添加书源',
          if (repository != null) '从备份迁移',
        ]) ...[
          const SizedBox(height: 14),
          GlassTextButton(
            fullWidth: true,
            onPressed: () => Navigator.pop(sheet, choice),
            child: AppText(choice),
          ),
        ],
        const SizedBox(height: 24),
        const ArchiveSection(title: '正文点按示意', code: 'READER / GESTURES'),
        const AppText('以下按当前通用设置展示。控件展开后，再点正文即可收起。'),
        for (var row = 0; row < 3; row++) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (var col = 0; col < 3; col++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ColoredBox(
                      color: Theme.of(
                        sheet,
                      ).colorScheme.surfaceContainerHighest,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: AppText(
                          readerTapAt(
                            prefs,
                            (col + .5) / 3,
                            (row + .5) / 3,
                          ).label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        GlassTextButton(
          fullWidth: true,
          onPressed: () => Navigator.pop(sheet),
          child: AppText(state.showWelcome ? '跳过，稍后在使用帮助查看' : '知道了'),
        ),
      ],
    ),
  );
  if (state.showWelcome) await state.dismissWelcome();
  if (!context.mounted) return;
  switch (action) {
    case '导入本地书':
      final importer = LocalBookImporter(books: local!, library: state);
      try {
        await importer.openImportPage(context);
      } finally {
        importer.dispose();
      }
    case '添加书源':
      await pushNovelPage<void>(
        context,
        BookSourcesPage(
          library: sources!,
          repository: repository,
          onOpenBook: (page, book) =>
              openDetail(page, book, state, repository!),
        ),
        reduceMotion: state.reduceMotion,
      );
    case '从备份迁移':
      await pushNovelPage<void>(
        context,
        LibraryBackupPage(state: state, repository: repository!),
        reduceMotion: state.reduceMotion,
      );
  }
}
