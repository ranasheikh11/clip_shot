import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/capture_item.dart';
import '../services/clipboard_service.dart';
import '../state/app_controller.dart';
import '../state/history_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  String _query = '';
  bool _onlyFavorites = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<CaptureItem> _filter(List<CaptureItem> all) {
    final q = _query.trim().toLowerCase();
    return all.where((i) {
      if (_onlyFavorites && !i.favorite) return false;
      return q.isEmpty || i.extractedText.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _copyText(CaptureItem item) async {
    final app = context.read<AppController>();
    final ok = await ClipboardService.copyText(item.extractedText);
    app.toast(ok ? 'Text copied' : 'No text to copy');
  }

  Future<void> _copyImage(CaptureItem item) async {
    final app = context.read<AppController>();
    final bytes = await app.loadImageBytes(item);
    if (bytes == null) {
      app.toast('Image file is no longer available');
      return;
    }
    final ok = await ClipboardService.copyImage(bytes);
    app.toast(ok ? 'Image copied' : 'Could not copy image');
  }

  Future<void> _saveImage(CaptureItem item) async {
    final app = context.read<AppController>();
    final bytes = await app.loadImageBytes(item);
    if (bytes == null) {
      app.toast('Image file is no longer available');
      return;
    }
    await app.saveImage(bytes);
  }

  void _delete(CaptureItem item) {
    final store = context.read<HistoryStore>();
    final messenger = context.read<AppController>().messengerKey.currentState;
    final pending = store.deleteWithUndo(item);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Capture deleted'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: 'Undo', onPressed: pending.undo),
        ),
      ).closed.then((reason) {
        if (reason != SnackBarClosedReason.action) pending.commitNow();
      });
  }

  Future<void> _confirmClear() async {
    final store = context.read<HistoryStore>();
    final app = context.read<AppController>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all history?'),
        content: const Text(
          'All saved screenshots and extracted text will be permanently deleted from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.colors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (sure == true) {
      await store.clearAll();
      app.toast('History cleared');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<HistoryStore>();
    final app = context.read<AppController>();
    final c = context.colors;
    final theme = Theme.of(context);
    final items = _filter(store.items);

    final groups = <String, List<CaptureItem>>{};
    for (final i in items) {
      groups.putIfAbsent(Formatters.groupLabel(i.createdAt), () => []).add(i);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('History', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      store.items.isEmpty
                          ? 'Search captures by any text found inside them.'
                          : '${Formatters.plural(store.items.length, 'capture')} · '
                              '${Formatters.plural(store.totalWords, 'word')} extracted',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: c.inkMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (store.items.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: _confirmClear,
                  icon: const Icon(Icons.delete_outline_rounded, size: 15),
                  label: const Text('Clear all'),
                  style: OutlinedButton.styleFrom(foregroundColor: c.inkMuted),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Search captured text…',
                      prefixIcon: Icon(Icons.search_rounded, size: 17, color: c.inkMuted),
                      prefixIconConstraints: const BoxConstraints(minWidth: 36),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 15),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _FilterToggle(
                label: 'Starred',
                selected: _onlyFavorites,
                onTap: () => setState(() => _onlyFavorites = !_onlyFavorites),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: c.line),
        Expanded(
          child: !store.loaded
              ? Center(child: CircularProgressIndicator(strokeWidth: 2, color: c.inkMuted))
              : store.items.isEmpty
                  ? EmptyState(
                      icon: Icons.photo_library_outlined,
                      title: 'No captures yet',
                      message: 'Screenshots and extracted text you save will appear here.',
                      action: OutlinedButton.icon(
                        onPressed: () => app.tab = AppTab.home,
                        icon: const Icon(Icons.crop_free_rounded, size: 16),
                        label: const Text('Back to Home'),
                      ),
                    )
                  : items.isEmpty
                      ? EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No results',
                          message: _onlyFavorites && _query.isEmpty
                              ? 'Star a capture to filter it here.'
                              : 'No captures match “${_query.trim()}”.',
                        )
                      : CustomScrollView(
                          slivers: [
                            for (final entry in groups.entries) ...[
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(32, 20, 32, 10),
                                sliver: SliverToBoxAdapter(
                                  child: Text(
                                    entry.key,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: c.inkMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                sliver: SliverGrid(
                                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 290,
                                    mainAxisExtent: 258,
                                    mainAxisSpacing: 14,
                                    crossAxisSpacing: 14,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, i) {
                                      final item = entry.value[i];
                                      return _HistoryCard(
                                        key: ValueKey(item.id),
                                        item: item,
                                        query: _query,
                                        onOpen: () => app.openItem(item),
                                        onCopyText: () => _copyText(item),
                                        onCopyImage: () => _copyImage(item),
                                        onSaveImage: () => _saveImage(item),
                                        onFavorite: () => store.toggleFavorite(item),
                                        onDelete: () => _delete(item),
                                      );
                                    },
                                    childCount: entry.value.length,
                                  ),
                                ),
                              ),
                            ],
                            const SliverToBoxAdapter(child: SizedBox(height: 32)),
                          ],
                        ),
        ),
      ],
    );
  }
}

class _FilterToggle extends StatelessWidget {
  const _FilterToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? c.surfaceAlt : c.surface,
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(color: selected ? c.lineStrong : c.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 16,
                color: selected ? const Color(0xFFE5A336) : c.inkMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: selected ? c.ink : c.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatefulWidget {
  const _HistoryCard({
    super.key,
    required this.item,
    required this.query,
    required this.onOpen,
    required this.onCopyText,
    required this.onCopyImage,
    required this.onSaveImage,
    required this.onFavorite,
    required this.onDelete,
  });

  final CaptureItem item;
  final String query;
  final VoidCallback onOpen;
  final VoidCallback onCopyText;
  final VoidCallback onCopyImage;
  final VoidCallback onSaveImage;
  final VoidCallback onFavorite;
  final VoidCallback onDelete;

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final item = widget.item;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: _hover ? c.lineStrong : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: c.stage, child: CaptureThumb(item: item)),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 120),
                        opacity: item.favorite || _hover ? 1 : 0,
                        child: GestureDetector(
                          onTap: widget.onFavorite,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: c.surface.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: c.line),
                            ),
                            child: Icon(
                              item.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 15,
                              color: item.favorite ? const Color(0xFFE5A336) : c.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.line)),
                ),
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 36,
                      child: item.hasText
                          ? HighlightedText(
                              item.extractedText.replaceAll(RegExp(r'\s+'), ' '),
                              query: widget.query,
                              maxLines: 2,
                              style: TextStyle(fontSize: 12.5, height: 1.4, color: c.ink),
                            )
                          : Text(
                              'No text detected',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.inkMuted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.hasText
                                ? '${Formatters.friendlyTime(item.createdAt)} · ${Formatters.plural(item.wordCount, 'word')}'
                                : Formatters.friendlyTime(item.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.inkMuted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'More',
                          icon: Icon(Icons.more_horiz_rounded, size: 17, color: c.inkMuted),
                          onSelected: (v) {
                            switch (v) {
                              case 'text':
                                widget.onCopyText();
                              case 'image':
                                widget.onCopyImage();
                              case 'save':
                                widget.onSaveImage();
                              case 'fav':
                                widget.onFavorite();
                              case 'delete':
                                widget.onDelete();
                            }
                          },
                          itemBuilder: (_) => [
                            if (item.hasText)
                              const PopupMenuItem(value: 'text', child: Text('Copy text')),
                            const PopupMenuItem(value: 'image', child: Text('Copy image')),
                            const PopupMenuItem(value: 'save', child: Text('Save image…')),
                            PopupMenuItem(
                              value: 'fav',
                              child: Text(item.favorite ? 'Remove star' : 'Star capture'),
                            ),
                            const PopupMenuDivider(),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete', style: TextStyle(color: c.danger)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
