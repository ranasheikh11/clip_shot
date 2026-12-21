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
    final recent = history.items.take(8).toList();

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 36),
          children: [
            // ── Header ──
            Text('Home', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'Extract text from screenshots, annotate, and keep a searchable archive.',
              style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted),
            ),
            const SizedBox(height: 24),

            if (PlatformInfo.isMac && !app.screenAccessGranted) ...[
              _PermissionBanner(onFix: app.openPermissionSettings),
              const SizedBox(height: 16),
            ],

            // ── Primary capture surface ──
            _CaptureSurface(app: app),
            const SizedBox(height: 12),

            // ── Secondary actions ──
            _QuickActions(app: app),
            const SizedBox(height: 32),

            // ── Recent captures ──
            Row(
              children: [
                Text('Recent captures', style: theme.textTheme.titleLarge),
                const Spacer(),
                if (recent.isNotEmpty)
                  TextButton(
                    onPressed: () => app.tab = AppTab.history,
                    child: const Text('See all'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (recent.isEmpty)
              _EmptyRecent(shortcut: PlatformInfo.captureShortcut)
            else
              SizedBox(
                height: 196,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => _RecentCard(
                    item: recent[i],
                    onTap: () => app.openItem(recent[i]),
                  ),
                ),
              ),

            const SizedBox(height: 24),
            Divider(height: 1, color: c.line),
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (history.items.isNotEmpty)
                  Text(
                    '${Formatters.plural(history.items.length, 'capture')} · '
                    '${Formatters.plural(history.totalWords, 'word')} extracted',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                if (PlatformInfo.isDesktop)
                  Text(
                    'Closing the window keeps ClipShot running in the '
                    '${PlatformInfo.isMac ? 'menu bar' : 'system tray'}.',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CaptureSurface extends StatelessWidget {
  const _CaptureSurface({required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final web = PlatformInfo.isWeb;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: c.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  web ? 'Share a window or tab' : 'Capture an area',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(
                    web
                        ? 'Select a screen or tab, crop to the text you need, and copy it directly inside your browser.'
                        : 'Select any region on your screen. Text is recognized locally on this device and copied automatically.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: c.surfaceAlt,
                          side: BorderSide(color: c.lineStrong),
                          foregroundColor: c.ink,
                        ),
                        onPressed: app.busy
                            ? null
                            : () => app.capture(web ? CaptureKind.screen : CaptureKind.region),
                        icon: app.busy
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 1.8, color: c.ink),
                              )
                            : Icon(
                                web ? Icons.screen_share_outlined : Icons.crop_free_rounded,
                                size: 16,
                              ),
                        label: Text(web ? 'Share screen' : 'Select region'),
                      ),
                    ),
                    if (!web) ...[
                      Text('or', style: theme.textTheme.bodySmall),
                      ShortcutKeys(PlatformInfo.captureShortcut),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const SizedBox(width: 28),
            _SelectionWireframe(colors: c),
          ],
        ],
      ),
    );
  }
}

/// Minimal geometric illustration of a marquee selection over text lines.
class _SelectionWireframe extends StatelessWidget {
  const _SelectionWireframe({required this.colors});
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 210,
      height: 124,
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.line),
      ),
      child: CustomPaint(
        painter: _WireframePainter(colors),
      ),
    );
  }
}

class _WireframePainter extends CustomPainter {
  _WireframePainter(this.c);
  final AppColors c;

  @override
  void paint(Canvas canvas, Size size) {
    // Window chrome dots
    final dotPaint = Paint()..color = c.lineStrong;
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(14 + i * 10, 13), 2.5, dotPaint);
    }
    canvas.drawLine(
      const Offset(0, 24),
      Offset(size.width, 24),
      Paint()
        ..color = c.line
        ..strokeWidth = 1,
    );

    // Subtle skeleton text lines
    final barPaint = Paint()..color = c.surfaceAlt;
    void bar(double x, double y, double w, [double h = 6]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(3)),
        barPaint,
      );
    }

    bar(18, 38, 92);
    bar(18, 52, 146);
    bar(18, 66, 128);
    bar(18, 80, 160);
    bar(18, 98, 76);

    // Highlighted marquee selection
    const sel = Rect.fromLTWH(14, 46, 152, 46);
    canvas.drawRect(
      sel,
      Paint()..color = c.accent.withValues(alpha: 0.09),
    );

    // Crisp dashed border
    final borderPaint = Paint()
      ..color = c.accent.withValues(alpha: 0.75)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    _drawDashedRect(canvas, sel, borderPaint, 4, 3);

    // Corner handles
    final handleFill = Paint()..color = c.surface;
    final handleStroke = Paint()
      ..color = c.accent
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    for (final pt in [sel.topLeft, sel.topRight, sel.bottomLeft, sel.bottomRight]) {
      final r = Rect.fromCenter(center: pt, width: 6, height: 6);
      canvas.drawRect(r, handleFill);
      canvas.drawRect(r, handleStroke);
    }
  }

  void _drawDashedRect(Canvas canvas, Rect rect, Paint paint, double dash, double gap) {
    final path = Path()..addRect(rect);
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = (d + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WireframePainter old) => old.c != c;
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
          icon: Icons.desktop_windows_outlined,
          title: 'Full screen',
          subtitle: 'Entire display',
          onTap: () => app.capture(CaptureKind.screen),
        ),
        _ActionTile(
          icon: Icons.web_asset_outlined,
          title: 'Window',
          subtitle: 'Single app window',
          onTap: () => app.capture(CaptureKind.window),
        ),
      ],
      _ActionTile(
        icon: Icons.content_paste_outlined,
        title: 'Clipboard',
        subtitle: 'Read copied image',
        onTap: app.importFromClipboard,
      ),
      _ActionTile(
        icon: Icons.folder_open_outlined,
        title: 'Open file',
        subtitle: 'PNG, JPG, WebP',
        onTap: app.importFromFile,
      ),
    ];

    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 700 ? tiles.length : 2;
      const gap = 10.0;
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
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: _hover ? c.surfaceAlt : c.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: _hover ? c.lineStrong : c.line),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 18,
                color: _hover ? c.ink : c.inkMuted,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.inkMuted),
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

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onFix});
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const amber = Color(0xFFD9941A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, size: 18, color: amber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Screen Recording permission required',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Allow ClipShot in System Settings → Privacy & Security, then quit and reopen.',
                  style: TextStyle(fontSize: 12, color: c.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onFix,
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}

class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent({required this.shortcut});
  final String shortcut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Row(
        children: [
          Icon(Icons.history_rounded, size: 18, color: c.inkMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              PlatformInfo.isWeb
                  ? 'No captures yet. Your recent screenshots will appear here.'
                  : 'No captures yet. Press $shortcut from any app to start.',
              style: TextStyle(fontSize: 13, color: c.inkMuted),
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
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 224,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: _hover ? c.lineStrong : c.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ColoredBox(
                  color: c.stage,
                  child: CaptureThumb(item: item, cacheWidth: 520),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.line)),
                ),
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.hasText
                          ? item.extractedText.replaceAll(RegExp(r'\s+'), ' ')
                          : 'No text detected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: item.hasText ? c.ink : c.inkMuted,
                        fontStyle: item.hasText ? FontStyle.normal : FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.friendlyTime(item.createdAt),
                      style: TextStyle(fontSize: 11.5, color: c.inkMuted),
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
