import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../services/screenshot_service.dart';
import '../state/app_controller.dart';
import '../state/history_store.dart';
import '../theme/app_theme.dart';
import '../utils/platform_info.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

/// Sidebar (or bottom bar on narrow windows) + the three main pages.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _pages = <Widget>[HomeScreen(), HistoryScreen(), SettingsScreen()];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final c = context.colors;
    final narrow = MediaQuery.sizeOf(context).width < 760;

    final body = IndexedStack(index: app.tab.index, children: _pages);

    if (narrow) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: SafeArea(child: body),
        bottomNavigationBar: NavigationBar(
          backgroundColor: c.surface,
          indicatorColor: c.accentSoft,
          selectedIndex: app.tab.index,
          onDestinationSelected: (i) => app.tab = AppTab.values[i],
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.photo_library_outlined), selectedIcon: Icon(Icons.photo_library_rounded), label: 'History'),
            NavigationDestination(icon: Icon(Icons.tune_rounded), selectedIcon: Icon(Icons.tune_rounded), label: 'Settings'),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.canvas,
      body: Row(
        children: [
          _Sidebar(app: app),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final count = context.select<HistoryStore, int>((h) => h.items.length);
    final web = PlatformInfo.isWeb;

    Widget top = SizedBox(height: PlatformInfo.isMac ? 52 : 24);
    if (PlatformInfo.isDesktop) top = DragToMoveArea(child: top);

    return Container(
      width: 236,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          top,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const AppLogo(size: 34),
                const SizedBox(width: 10),
                Text('ClipShot', style: theme.textTheme.titleLarge?.copyWith(fontSize: 19)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: FilledButton.icon(
              onPressed: app.busy
                  ? null
                  : () => app.capture(web ? CaptureKind.screen : CaptureKind.region),
              icon: Icon(web ? Icons.screen_share_rounded : Icons.crop_free_rounded, size: 19),
              label: Text(web ? 'Share screen' : 'New capture'),
            ),
          ),
          const SizedBox(height: 18),
          _NavItem(
            icon: Icons.home_rounded,
            label: 'Home',
            selected: app.tab == AppTab.home,
            onTap: () => app.tab = AppTab.home,
          ),
          _NavItem(
            icon: Icons.photo_library_rounded,
            label: 'History',
            badge: count == 0 ? null : '$count',
            selected: app.tab == AppTab.history,
            onTap: () => app.tab = AppTab.history,
          ),
          _NavItem(
            icon: Icons.tune_rounded,
            label: 'Settings',
            selected: app.tab == AppTab.settings,
            onTap: () => app.tab = AppTab.settings,
          ),
          const Spacer(),
          if (!web)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('From anywhere', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  ShortcutKeys(PlatformInfo.captureShortcut),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? c.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 20, color: selected ? c.accent : c.inkMuted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: selected ? c.accent : c.ink,
                    ),
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: selected ? c.accent.withValues(alpha: 0.15) : c.surfaceAlt,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? c.accent : c.inkMuted,
                      ),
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
