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
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 40),
          children: [
            Text('Settings', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text('Make ClipShot feel like yours.',
                style: theme.textTheme.bodyMedium?.copyWith(color: c.inkMuted)),
            const SizedBox(height: 24),

            _Section(
              title: 'Capturing',
              children: [
                _SettingRow(
                  title: 'Copy text automatically',
                  subtitle: 'As soon as a capture is read, the words land on your clipboard.',
                  trailing: Switch(value: s.autoCopyText, onChanged: s.setAutoCopyText),
                ),
                _SettingRow(
                  title: 'Keep captures in history',
                  subtitle: 'Turn off if you\'d rather nothing is saved to disk.',
                  trailing: Switch(value: s.saveToHistory, onChanged: s.setSaveToHistory),
                ),
                if (PlatformInfo.isDesktop)
                  _SettingRow(
                    title: 'Global shortcut',
                    subtitle: 'Start a capture from any app.',
                    leading: ShortcutKeys(PlatformInfo.captureShortcut),
                    trailing: Switch(value: s.globalShortcut, onChanged: s.setGlobalShortcut),
                  ),
              ],
            ),

            _Section(
              title: 'Reading text',
              children: [
                _SettingRow(
                  title: 'Engine',
                  subtitle: PlatformInfo.isWeb
                      ? 'Runs in your browser. The engine and language data are downloaded '
                          'once; your pictures never leave the tab.'
                      : 'Runs on this device — no internet needed.',
                  trailing: Text(
                    PlatformInfo.ocrEngineName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _SettingRow(
                  title: 'Language',
                  subtitle: PlatformInfo.isMac
                      ? 'Bengali and Hindi aren\'t supported by Apple Vision; the web and Linux builds read them.'
                      : 'Pick the language you read most. You can also change it per capture.',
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
                  subtitle: 'Follow your system, or choose.',
                  trailing: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      selectedBackgroundColor: c.accentSoft,
                      selectedForegroundColor: c.accent,
                      foregroundColor: c.inkMuted,
                      side: BorderSide(color: c.line),
                    ),
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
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
              title: 'History',
              children: [
                _SettingRow(
                  title: 'How many to keep',
                  subtitle: 'Older captures are removed automatically. Favourites are never removed.',
                  trailing: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: const [50, 100, 200, 500, 0].contains(s.historyLimit)
                          ? s.historyLimit
                          : 200,
                      borderRadius: BorderRadius.circular(12),
                      items: const [
                        DropdownMenuItem(value: 50, child: Text('50')),
                        DropdownMenuItem(value: 100, child: Text('100')),
                        DropdownMenuItem(value: 200, child: Text('200')),
                        DropdownMenuItem(value: 500, child: Text('500')),
                        DropdownMenuItem(value: 0, child: Text('Everything')),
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
                      ? 'Nothing saved right now.'
                      : 'Deletes ${Formatters.plural(history.items.length, 'capture')} and their pictures.',
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.danger,
                      side: BorderSide(color: c.danger.withValues(alpha: 0.5)),
                    ),
                    onPressed: history.items.isEmpty
                        ? null
                        : () async {
                            final sure = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Clear your whole history?'),
                                content: const Text('This can\'t be undone.'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Keep everything'),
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
            Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppLogo(size: 44),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${AppInfo.name} ${AppInfo.version}', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'Your screenshots stay on your device. There are no accounts, no analytics '
                          'and no uploads.',
                          style: theme.textTheme.bodySmall?.copyWith(color: c.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: c.inkMuted,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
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
                  if (i > 0) Divider(height: 1, indent: 18, endIndent: 18, color: c.line),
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
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                const SizedBox(height: 3),
                Text(subtitle, style: theme.textTheme.bodySmall),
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

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: OcrLanguage.byId(value).id,
        borderRadius: BorderRadius.circular(12),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        items: [
          for (final l in OcrLanguage.all) DropdownMenuItem(value: l.id, child: Text(l.label)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}
