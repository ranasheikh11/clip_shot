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
    app.toast(ok ? 'Text copied' : 'This capture has no text to copy.');
  }

  Future<void> _copyImage(CaptureItem item) async {
    final app = context.read<AppController>();
    final bytes = await app.loadImageBytes(item);
    if (bytes == null) {
      app.toast('The picture isn\'t available any more.');
      return;
    }
    final ok = await ClipboardService.copyImage(bytes);
    app.toast(ok ? 'Picture copied' : 'Couldn\'t copy the picture here.');
  }

  Future<void> _saveImage(CaptureItem item) async {
    final app = context.read<AppController>();
    final bytes = await app.loadImageBytes(item);
    if (bytes == null) {
      app.toast('The picture isn\'t available any more.');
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
        title: const Text('Clear your whole history?'),
        content: const Text(
          'Every saved picture and its text will be deleted from this device. '
          'This can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep everything'),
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

    // Group by day-ish labels, keeping newest first.
    final groups = <String, List<CaptureItem>>{};
    for (final i in items) {
      groups.putIfAbsent(Formatters.groupLabel(i.createdAt), () => []).add(i);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 8),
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
                          ? 'Everything you capture lives here, searchable by the words inside.'
                          : '${Formatters.plural(store.items.length, 'capture')} · '
                              '${Formatters.plural(store.totalWords, 'word')} read',
                      style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted),
                    ),
                  ],
                ),
              ),
              if (store.items.isNotEmpty)
                TextButton.icon(
                  onPressed: _confirmClear,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Clear all'),
                  style: TextButton.styleFrom(foregroundColor: c.inkMuted),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 12, 32, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search the text inside your captures…',
                    prefixIcon: Icon(Icons.search_rounded, color: c.inkMuted),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilterChip(
                label: const Text('Favourites'),
                avatar: Icon(
                  _onlyFavorites ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 18,
                  color: _onlyFavorites ? const Color(0xFFF5A524) : c.inkMuted,
                ),
                selected: _onlyFavorites,
                showCheckmark: false,
                onSelected: (v) => setState(() => _onlyFavorites = v),
                backgroundColor: c.surfaceAlt,
                selectedColor: c.accentSoft,
                side: BorderSide.none,
                shape: const StadiumBorder(),
              ),
            ],
          ),
        ),
        Expanded(
          child: !store.loaded
              ? const Center(child: CircularProgressIndicator())
              : store.items.isEmpty
                  ? EmptyState(
                      icon: Icons.photo_library_outlined,
                      title: 'Nothing here yet',
                      message: 'Take your first screenshot and it\'ll be waiting for you here.',
                      action: FilledButton.icon(
                        onPressed: () => app.tab = AppTab.home,
                        icon: const Icon(Icons.crop_free_rounded, size: 18),
                        label: const Text('Go capture something'),
                      ),
                    )
                  : items.isEmpty
                      ? EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No matches',
                          message: _onlyFavorites && _query.isEmpty
                              ? 'You haven\'t starred anything yet.'
                              : 'Nothing contains “${_query.trim()}”. Try a shorter word?',
                        )
                      : CustomScrollView(
                          slivers: [
                            for (final entry in groups.entries) ...[
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(32, 14, 32, 10),
                                sliver: SliverToBoxAdapter(
                                  child: Text(
                                    entry.key,
                                    style: theme.textTheme.titleMedium?.copyWith(color: c.inkMuted),
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                sliver: SliverGrid(
                                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 310,
                                    mainAxisExtent: 306,
                                    mainAxisSpacing: 16,
                                    crossAxisSpacing: 16,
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
    final theme = Theme.of(context);
    final item = widget.item;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: _hover ? c.accent.withValues(alpha: 0.55) : c.line),
          boxShadow: _hover
              ? [BoxShadow(color: c.accent.withValues(alpha: 0.10), blurRadius: 18, offset: const Offset(0, 6))]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: c.surfaceAlt, child: CaptureThumb(item: item)),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 140),
                          opacity: item.favorite || _hover ? 1 : 0,
                          child: Material(
                            color: c.surface.withValues(alpha: 0.92),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: widget.onFavorite,
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  item.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                                  size: 18,
                                  color: item.favorite ? const Color(0xFFF5A524) : c.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 62,
                        child: item.hasText
                            ? HighlightedText(
                                item.extractedText.replaceAll(RegExp(r'\s+'), ' '),
                                query: widget.query,
                                maxLines: 3,
                                style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                              )
                            : Text(
                                'No text in this one',
                                style: theme.textTheme.bodyMedium?.copyWith(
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
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'More',
                            icon: Icon(Icons.more_horiz_rounded, size: 20, color: c.inkMuted),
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
                              const PopupMenuItem(value: 'image', child: Text('Copy picture')),
                              const PopupMenuItem(value: 'save', child: Text('Save picture…')),
                              PopupMenuItem(
                                value: 'fav',
                                child: Text(item.favorite ? 'Remove favourite' : 'Add to favourites'),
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
      ),
    );
  }
}
