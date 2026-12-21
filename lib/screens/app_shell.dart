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

/// Tonal sidebar (or bottom bar on narrow windows) + the three main views.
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
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.sidebar,
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            indicatorColor: c.surfaceAlt,
            height: 60,
            selectedIndex: app.tab.index,
            onDestinationSelected: (i) => app.tab = AppTab.values[i],
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined, size: 20),
                selectedIcon: Icon(Icons.home_rounded, size: 20),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.photo_library_outlined, size: 20),
                selectedIcon: Icon(Icons.photo_library_rounded, size: 20),
                label: 'History',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_rounded, size: 20),
                selectedIcon: Icon(Icons.tune_rounded, size: 20),
                label: 'Settings',
              ),
            ],
          ),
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
    final count = context.select<HistoryStore, int>((h) => h.items.length);
    final web = PlatformInfo.isWeb;

    Widget top = SizedBox(height: PlatformInfo.isMac ? 42 : 16);
    if (PlatformInfo.isDesktop) top = DragToMoveArea(child: top);

    return Container(
      width: 216,
      decoration: BoxDecoration(
        color: c.sidebar,
        border: Border(right: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          top,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(
              children: [
                const AppLogo(size: 24),
                const SizedBox(width: 9),
                Text(
                  'ClipShot',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: c.ink,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              height: 34,
              child: FilledButton.icon(
                onPressed: app.busy
                    ? null
                    : () => app.capture(web ? CaptureKind.screen : CaptureKind.region),
                icon: Icon(
                  web ? Icons.screen_share_outlined : Icons.crop_free_rounded,
                  size: 16,
                ),
                label: Text(web ? 'Share screen' : 'New capture'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              children: [
                _NavItem(
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  label: 'Home',
                  selected: app.tab == AppTab.home,
                  onTap: () => app.tab = AppTab.home,
                ),
                const SizedBox(height: 2),
                _NavItem(
                  icon: Icons.photo_library_outlined,
                  selectedIcon: Icons.photo_library_rounded,
                  label: 'History',
                  count: count == 0 ? null : count,
                  selected: app.tab == AppTab.history,
                  onTap: () => app.tab = AppTab.history,
                ),
                const SizedBox(height: 2),
                _NavItem(
                  icon: Icons.tune_rounded,
                  selectedIcon: Icons.tune_rounded,
                  label: 'Settings',
                  selected: app.tab == AppTab.settings,
                  onTap: () => app.tab = AppTab.settings,
                ),
              ],
            ),
          ),
          const Spacer(),
          if (!web) ...[
            Divider(height: 1, color: c.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Shortcut',
                      style: TextStyle(fontSize: 12, color: c.inkMuted),
                    ),
                  ),
                  ShortcutKeys(PlatformInfo.captureShortcut),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = widget.selected
        ? c.surfaceAlt
        : _hover
            ? c.surfaceAlt.withValues(alpha: 0.55)
            : Colors.transparent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(Radii.control - 1),
          ),
          child: Row(
            children: [
              Icon(
                widget.selected ? widget.selectedIcon : widget.icon,
                size: 17,
                color: widget.selected ? c.ink : c.inkMuted,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: widget.selected ? FontWeight.w500 : FontWeight.w400,
                    color: widget.selected ? c.ink : c.inkMuted,
                  ),
                ),
              ),
              if (widget.count != null)
                Text(
                  '${widget.count}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: c.inkMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
