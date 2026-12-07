import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../app_interactions.dart';
import '../app_ui.dart';
import '../feature_pages.dart';
import 'book_source.dart';
import 'book_source_manager.dart';

class BookSourcePage extends StatefulWidget {
  const BookSourcePage({
    super.key,
    required this.manager,
    this.reduceMotion = false,
  });

  final BookSourceManager manager;
  final bool reduceMotion;

  @override
  State<BookSourcePage> createState() => _BookSourcePageState();
}

class _BookSourcePageState extends State<BookSourcePage> {
  BookSourceManager get manager => widget.manager;

  Future<void> _selectSource(BookSourceDescriptor source) async {
    await manager.selectSource(source.id);
    if (!mounted) return;
    showNovelFeedback(context, '已切换书源：${source.name}');
  }

  Future<void> _editToken() async {
    final controller = TextEditingController(text: manager.noveliaToken);
    try {
      final result = await showJellySheet<String>(
        context: context,
        reduceMotion: widget.reduceMotion,
        builder: (sheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            14,
            24,
            MediaQuery.viewInsetsOf(sheet).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '机翻机器人账号 Token',
                code: 'NOVELIA / AUTH',
              ),
              const SizedBox(height: 10),
              AppText(
                '普通 Web 作品免登录即可阅读；若需浏览全站或个人收藏，可填入 n.novelia.cc 的登录 Token（留空则为游客模式）。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: Theme.of(sheet).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(
                  hintText: '粘贴 Bearer Token（可留空）',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GlassTextButton(
                      onPressed: () => Navigator.pop(sheet, ''),
                      child: const AppText('清除并设为游客'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassPillButton(
                      icon: CupertinoIcons.checkmark,
                      label: '保存',
                      onPressed: () =>
                          Navigator.pop(sheet, controller.text.trim()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      if (result == null || !mounted) return;
      await manager.setNoveliaToken(result);
      if (!mounted) return;
      showNovelFeedback(
        context,
        result.isEmpty ? '已清除 Token（游客模式）' : '已保存机翻机器人 Token',
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _importLegadoJson() async {
    final controller = TextEditingController();
    try {
      final raw = await showJellySheet<String>(
        context: context,
        reduceMotion: widget.reduceMotion,
        builder: (sheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            14,
            24,
            MediaQuery.viewInsetsOf(sheet).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '导入 Legado 书源 JSON',
                code: 'SOURCE / LEGADO',
              ),
              const SizedBox(height: 10),
              AppText(
                '支持单个书源对象或数组 JSON。仅支持纯 CSS / HTML 规则书源；含复杂 @js: 脚本的书源会标注提示且可能部分不兼容。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: Theme.of(sheet).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLines: 7,
                minLines: 4,
                decoration: const InputDecoration(
                  hintText: '在此粘贴书源 JSON 文本...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              GlassPillButton(
                icon: CupertinoIcons.add,
                label: '解析并导入',
                onPressed: () => Navigator.pop(sheet, controller.text),
              ),
            ],
          ),
        ),
      );
      if (raw == null || raw.trim().isEmpty || !mounted) return;
      try {
        final imported = await manager.importLegadoJson(raw);
        if (!mounted) return;
        final jsCount = imported.where((s) => s.hasComplexJs).length;
        final hint = jsCount > 0 ? '（其中 $jsCount 个含 JS 规则，可能部分不兼容）' : '';
        showNovelFeedback(context, '成功导入 ${imported.length} 个书源$hint');
      } on FormatException catch (e) {
        if (mounted) showNovelFeedback(context, e.message);
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _removeCustom(BookSourceDescriptor source) async {
    await manager.removeCustomSource(source.id);
    if (!mounted) return;
    showNovelFeedback(context, '已删除书源：${source.name}');
  }

  @override
  Widget build(BuildContext context) {
    return ArchiveFeaturePage(
      title: '书源管理',
      code: 'SOURCES / CATALOG',
      child: AnimatedBuilder(
        animation: manager,
        builder: (context, _) {
          final sources = manager.allSources;
          final currentId = manager.activeSourceId;
          final scheme = Theme.of(context).colorScheme;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: featurePadding(context),
                children: [
                  const ArchiveSection(
                    title: '选择在线书源',
                    code: '01 / ACTIVE SOURCE',
                  ),
                  const SizedBox(height: 12),
                  for (final source in sources) ...[
                    _SourceCard(
                      source: source,
                      active: source.id == currentId,
                      onTap: () => _selectSource(source),
                      onDelete: source.isBuiltin
                          ? null
                          : () => _removeCustom(source),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 16),
                  const ArchiveSection(
                    title: '机翻机器人设置',
                    code: '02 / NOVELIA OPTIONS',
                  ),
                  const SizedBox(height: 12),
                  ContentPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AppText(
                          '正文译文模式',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        AppControls.segments<NoveliaLangMode>(
                          context,
                          groupValue: manager.noveliaLangMode,
                          children: {
                            for (final mode in NoveliaLangMode.values)
                              mode: AppText(mode.label),
                          },
                          onValueChanged: (mode) {
                            if (mode != null) {
                              manager.setNoveliaLangMode(mode);
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const AppText(
                                    '账号 Token',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  AppText(
                                    manager.noveliaToken.isEmpty
                                        ? '当前：游客模式（可直接看公开作品）'
                                        : '当前：已配置个人 Token',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GlassTextButton(
                              compact: true,
                              onPressed: _editToken,
                              child: const AppText('配置'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const ArchiveSection(
                    title: '导入自定义书源',
                    code: '03 / LEGADO JSON',
                  ),
                  const SizedBox(height: 12),
                  GlassPillButton(
                    icon: CupertinoIcons.tray_arrow_down,
                    label: '粘贴导入 Legado 书源 JSON',
                    onPressed: _importLegadoJson,
                  ),
                  const SizedBox(height: 12),
                  AppText(
                    '提示：切换书源后返回「发现」页会自动刷新书单；已加入书架缓存的书籍仍可正常打开。',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.source,
    required this.active,
    required this.onTap,
    this.onDelete,
  });

  final BookSourceDescriptor source;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ContentPanel(
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            active
                ? CupertinoIcons.checkmark_circle_fill
                : CupertinoIcons.circle,
            size: 22,
            color: active ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: AppText(
                        source.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: scheme.primary.withValues(
                          alpha: active ? 0.14 : 0.08,
                        ),
                      ),
                      child: AppText(
                        source.isBuiltin
                            ? '内置'
                            : (source.hasComplexJs ? '含JS' : 'CSS'),
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                AppText(
                  source.subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (onDelete != null) ...[
            const SizedBox(width: 8),
            GlassTextButton(
              compact: true,
              onPressed: onDelete,
              child: const AppText('删除'),
            ),
          ],
        ],
      ),
    );
  }
}
