import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/ocr_languages.dart';
import '../services/settings_service.dart';
import '../state/app_controller.dart';
import '../state/history_store.dart';
import '../theme/app_theme.dart';
import '../utils/app_info.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsService>();
    final history = context.watch<HistoryStore>();
    final app = context.read<AppController>();
    final c = context.colors;
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 40),
          children: [
            Text('Settings', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'Preferences for capture, OCR, and local history.',
              style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted),
            ),
            const SizedBox(height: 28),

            _Section(
              title: 'Capture',
              children: [
                _SettingRow(
                  title: 'Copy text automatically',
                  subtitle: 'Place recognized text on the clipboard immediately after capture.',
                  trailing: Switch(value: s.autoCopyText, onChanged: s.setAutoCopyText),
                ),
                _SettingRow(
                  title: 'Save captures to history',
                  subtitle: 'Store screenshots and text locally on this device.',
                  trailing: Switch(value: s.saveToHistory, onChanged: s.setSaveToHistory),
                ),
                if (PlatformInfo.isDesktop)
                  _SettingRow(
                    title: 'Global shortcut',
                    subtitle: 'Trigger region capture from any application.',
                    leading: ShortcutKeys(PlatformInfo.captureShortcut),
                    trailing: Switch(value: s.globalShortcut, onChanged: s.setGlobalShortcut),
                  ),
              ],
            ),

            _Section(
              title: 'Text recognition',
              children: [
                _SettingRow(
                  title: 'OCR engine',
                  subtitle: PlatformInfo.isWeb
                      ? 'Runs inside the browser tab. Images are never uploaded.'
                      : 'Runs locally with no internet connection required.',
                  trailing: Text(
                    PlatformInfo.ocrEngineName,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.inkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                _SettingRow(
                  title: 'Default language',
                  subtitle: PlatformInfo.isMac
                      ? 'Apple Vision does not include Bengali or Hindi.'
                      : 'Can also be overridden per capture in the editor.',
                  trailing: _LanguagePicker(
                    value: s.ocrLanguage,
                    onChanged: s.setOcrLanguage,
                  ),
                ),
              ],
            ),

            _Section(
              title: 'Appearance',
              children: [
                _SettingRow(
                  title: 'Theme',
                  subtitle: 'Match system appearance or pick a mode.',
                  trailing: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      selectedBackgroundColor: c.surfaceAlt,
                      selectedForegroundColor: c.ink,
                      foregroundColor: c.inkMuted,
                      side: BorderSide(color: c.line),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.control),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('System')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (v) => s.setThemeMode(v.first),
                  ),
                ),
              ],
            ),

            _Section(
              title: 'Storage',
              children: [
                _SettingRow(
                  title: 'History limit',
                  subtitle: 'Oldest unstarred items are pruned automatically.',
                  trailing: _DropdownBox(
                    child: DropdownButton<int>(
                      value: const [50, 100, 200, 500, 0].contains(s.historyLimit)
                          ? s.historyLimit
                          : 200,
                      isDense: true,
                      borderRadius: BorderRadius.circular(Radii.control + 1),
                      style: TextStyle(fontSize: 12.5, color: c.ink, fontWeight: FontWeight.w500),
                      items: const [
                        DropdownMenuItem(value: 50, child: Text('50 items')),
                        DropdownMenuItem(value: 100, child: Text('100 items')),
                        DropdownMenuItem(value: 200, child: Text('200 items')),
                        DropdownMenuItem(value: 500, child: Text('500 items')),
                        DropdownMenuItem(value: 0, child: Text('Unlimited')),
                      ],
                      onChanged: (v) {
                        if (v != null) s.setHistoryLimit(v);
                      },
                    ),
                  ),
                ),
                _SettingRow(
                  title: 'Clear history',
                  subtitle: history.items.isEmpty
                      ? 'No saved captures.'
                      : 'Remove ${Formatters.plural(history.items.length, 'capture')} permanently.',
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: history.items.isEmpty ? c.inkMuted : c.danger,
                      side: BorderSide(
                        color: history.items.isEmpty
                            ? c.line
                            : c.danger.withValues(alpha: 0.45),
                      ),
                    ),
                    onPressed: history.items.isEmpty
                        ? null
                        : () async {
                            final sure = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Clear all history?'),
                                content: const Text('This action cannot be undone.'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: c.danger),
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Delete all'),
                                  ),
                                ],
                              ),
                            );
                            if (sure == true) {
                              await history.clearAll();
                              app.toast('History cleared');
                            }
                          },
                    child: const Text('Clear…'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            Divider(height: 1, color: c.line),
            const SizedBox(height: 16),
            Row(
              children: [
                const AppLogo(size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${AppInfo.name} ${AppInfo.version}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        'Local OCR only. No account, no analytics, no uploads.',
                        style: TextStyle(fontSize: 12, color: c.inkMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.inkMuted,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(Radii.card),
              border: Border.all(color: c.line),
            ),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: c.line),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.leading,
  });
  final String title;
  final String subtitle;
  final Widget trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12, color: c.inkMuted)),
                if (leading != null) ...[const SizedBox(height: 8), leading!],
              ],
            ),
          ),
          const SizedBox(width: 16),
          trailing,
        ],
      ),
    );
  }
}

class _DropdownBox extends StatelessWidget {
  const _DropdownBox({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: c.line),
      ),
      child: DropdownButtonHideUnderline(child: child),
    );
  }
}

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _DropdownBox(
      child: DropdownButton<String>(
        value: OcrLanguage.byId(value).id,
        isDense: true,
        borderRadius: BorderRadius.circular(Radii.control + 1),
        style: TextStyle(fontSize: 12.5, color: c.ink, fontWeight: FontWeight.w500),
        items: [
          for (final l in OcrLanguage.all)
            DropdownMenuItem(value: l.id, child: Text(l.label)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}
