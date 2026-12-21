import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/capture_item.dart';
import '../services/screenshot_service.dart';
import '../state/app_controller.dart';
import '../state/history_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import '../widgets/common.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final history = context.watch<HistoryStore>();
    final c = context.colors;
    final theme = Theme.of(context);
    final recent = history.items.take(6).toList();

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 40),
          children: [
            // ── Greeting ──
            Text(
              '${Formatters.greeting()}.',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Point at anything on your screen and I\'ll read the words out of it for you.',
              style: theme.textTheme.bodyLarge?.copyWith(color: c.inkMuted),
            ),
            const SizedBox(height: 24),

            if (PlatformInfo.isMac && !app.screenAccessGranted) ...[
              _PermissionBanner(onFix: app.openPermissionSettings),
              const SizedBox(height: 16),
            ],

            _HeroCard(app: app),
            const SizedBox(height: 16),
            _QuickActions(app: app),
            const SizedBox(height: 36),

            // ── Recent ──
            Row(
              children: [
                Expanded(
                  child: Text('Recent captures', style: theme.textTheme.titleLarge),
                ),
                if (history.items.length > recent.length || recent.isNotEmpty)
                  TextButton(
                    onPressed: () => app.tab = AppTab.history,
                    child: const Text('See all'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (recent.isEmpty)
              _FirstRunNote(shortcut: PlatformInfo.captureShortcut)
            else
              SizedBox(
                height: 214,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => _RecentCard(
                    item: recent[i],
                    onTap: () => app.openItem(recent[i]),
                  ),
                ),
              ),

            if (history.items.isNotEmpty) ...[
              const SizedBox(height: 28),
              Text(
                '${Formatters.plural(history.items.length, 'capture')} so far · '
                '${Formatters.plural(history.totalWords, 'word')} you didn\'t have to retype.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (PlatformInfo.isDesktop) ...[
              const SizedBox(height: 10),
              Text(
                'Tip: close this window and ClipShot keeps waiting in your '
                '${PlatformInfo.isMac ? 'menu bar' : 'system tray'}.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final web = PlatformInfo.isWeb;

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.card + 6),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.accentSoft, c.surface],
        ),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  web ? 'Share your screen, grab the text' : 'Grab an area of your screen',
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  web
                      ? 'Pick a window or tab, then crop to the part you care about. '
                          'The text is read right here in your browser.'
                      : 'Drag a box around what you need. The text is read on your device, '
                          'copied for you, and the picture is kept in your history.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: app.busy
                          ? null
                          : () => app.capture(web ? CaptureKind.screen : CaptureKind.region),
                      icon: app.busy
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: c.onAccent),
                            )
                          : Icon(web ? Icons.screen_share_rounded : Icons.crop_free_rounded, size: 20),
                      label: Text(web ? 'Share screen' : 'Capture an area'),
                    ),
                    if (!web)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('or press', style: theme.textTheme.bodySmall),
                          const SizedBox(width: 8),
                          ShortcutKeys(PlatformInfo.captureShortcut),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const SizedBox(width: 24),
            const AppLogo(size: 112),
          ],
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final web = PlatformInfo.isWeb;
    final tiles = <Widget>[
      if (!web) ...[
        _ActionTile(
          icon: Icons.desktop_windows_rounded,
          title: 'Full screen',
          subtitle: 'Everything at once',
          onTap: () => app.capture(CaptureKind.screen),
        ),
        _ActionTile(
          icon: Icons.web_asset_rounded,
          title: 'A window',
          subtitle: 'Click to pick one',
          onTap: () => app.capture(CaptureKind.window),
        ),
      ],
      _ActionTile(
        icon: Icons.content_paste_rounded,
        title: 'From clipboard',
        subtitle: 'Image you copied',
        onTap: app.importFromClipboard,
      ),
      _ActionTile(
        icon: Icons.folder_open_rounded,
        title: 'Open an image',
        subtitle: 'PNG, JPG, WebP…',
        onTap: app.importFromFile,
      ),
    ];

    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 760 ? tiles.length : 2;
      const gap = 12.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}

class _ActionTile extends StatefulWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends State<_ActionTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: _hover ? c.accent.withValues(alpha: 0.6) : c.line),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, size: 21, color: c.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(widget.subtitle,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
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

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onFix});
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF5A524).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: const Color(0xFFF5A524).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: Color(0xFFD98A00)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ClipShot needs permission to see your screen',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Turn on Screen Recording for ClipShot in System Settings. '
                  'Nothing is recorded or sent anywhere.',
                  style: theme.textTheme.bodySmall?.copyWith(color: c.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(onPressed: onFix, child: const Text('Open Settings')),
        ],
      ),
    );
  }
}

class _FirstRunNote extends StatelessWidget {
  const _FirstRunNote({required this.shortcut});
  final String shortcut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    return Panel(
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: c.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              PlatformInfo.isWeb
                  ? 'Nothing here yet. Your first capture will show up in this row.'
                  : 'Nothing here yet — try $shortcut from any app. I\'ll wait.',
              style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentCard extends StatefulWidget {
  const _RecentCard({required this.item, required this.onTap});
  final CaptureItem item;
  final VoidCallback onTap;

  @override
  State<_RecentCard> createState() => _RecentCardState();
}

class _RecentCardState extends State<_RecentCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 236,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: _hover ? c.accent.withValues(alpha: 0.6) : c.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ColoredBox(
                  color: c.surfaceAlt,
                  child: CaptureThumb(item: item, cacheWidth: 520),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.hasText
                          ? item.extractedText.replaceAll(RegExp(r'\s+'), ' ')
                          : 'No text in this one',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.35,
                        color: item.hasText ? c.ink : c.inkMuted,
                        fontStyle: item.hasText ? FontStyle.normal : FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(Formatters.friendlyTime(item.createdAt), style: theme.textTheme.bodySmall),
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
