import 'package:flutter/material.dart';

import '../services/ocr_languages.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import '../utils/text_insights.dart';

enum OcrPhase { reading, done, empty, unavailable, failed }

enum TidyAction { joinLines, removeBlank, trimSpaces, upper, lower }

/// The right-hand side of the editor: the text we found, ready to edit & copy.
class TextPanel extends StatelessWidget {
  const TextPanel({
    super.key,
    required this.controller,
    required this.phase,
    required this.message,
    required this.confidence,
    required this.languageId,
    required this.onLanguageChanged,
    required this.onRescan,
    required this.onCopy,
    required this.onTidy,
    required this.onOpenInsight,
  });

  final TextEditingController controller;
  final OcrPhase phase;
  final String? message;
  final double? confidence;
  final String languageId;
  final ValueChanged<String> onLanguageChanged;
  final VoidCallback onRescan;
  final VoidCallback onCopy;
  final ValueChanged<TidyAction> onTidy;
  final ValueChanged<Insight> onOpenInsight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(left: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text('Text in this picture', style: theme.textTheme.titleMedium),
                ),
                _LanguageMenu(value: languageId, onChanged: onLanguageChanged),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: _Status(phase: phase, message: message, confidence: confidence),
          ),

          // ── Editable text ──
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(Radii.control + 4),
                ),
                child: TextField(
                  controller: controller,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.all(14),
                    hintText: phase == OcrPhase.reading
                        ? ''
                        : 'Whatever ClipShot reads shows up here. '
                            'You can fix typos before you copy it.',
                  ),
                ),
              ),
            ),
          ),

          // ── Smart finds ──
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final found = TextInsights.find(value.text);
              if (found.isEmpty) return const SizedBox(height: 8);
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final i in found) _InsightChip(insight: i, onTap: () => onOpenInsight(i)),
                  ],
                ),
              );
            },
          ),

          // ── Footer ──
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Row(
              children: [
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final words = TextInsights.wordCount(value.text);
                    return Text(
                      words == 0 ? '' : Formatters.plural(words, 'word'),
                      style: theme.textTheme.bodySmall,
                    );
                  },
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Read the picture again',
                  onPressed: phase == OcrPhase.reading ? null : onRescan,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                PopupMenuButton<TidyAction>(
                  tooltip: 'Tidy up the text',
                  onSelected: onTidy,
                  icon: Icon(Icons.auto_fix_high_rounded, size: 20, color: c.inkMuted),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: TidyAction.joinLines,
                      child: Text('Join lines into paragraphs'),
                    ),
                    PopupMenuItem(
                      value: TidyAction.removeBlank,
                      child: Text('Remove blank lines'),
                    ),
                    PopupMenuItem(
                      value: TidyAction.trimSpaces,
                      child: Text('Trim extra spaces'),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(value: TidyAction.upper, child: Text('UPPERCASE')),
                    PopupMenuItem(value: TidyAction.lower, child: Text('lowercase')),
                  ],
                ),
                const SizedBox(width: 6),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) => FilledButton.icon(
                    onPressed: value.text.trim().isEmpty ? null : onCopy,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy text'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.phase, required this.message, required this.confidence});
  final OcrPhase phase;
  final String? message;
  final double? confidence;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.bodySmall;

    switch (phase) {
      case OcrPhase.reading:
        return Row(children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
          ),
          const SizedBox(width: 10),
          Text('Reading your screenshot…', style: style),
        ]);
      case OcrPhase.done:
        final pct = confidence == null ? null : (confidence! * 100).round();
        return Row(children: [
          Icon(Icons.check_circle_rounded, size: 16, color: c.success),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              pct == null
                  ? 'Done — ${PlatformInfo.ocrEngineName}'
                  : 'Done — about $pct% sure',
              style: style,
            ),
          ),
        ]);
      case OcrPhase.empty:
        return _note(context, Icons.search_off_rounded, c.inkMuted,
            'No text spotted. Crop closer or pick another language, then read again.');
      case OcrPhase.unavailable:
      case OcrPhase.failed:
        return _note(context, Icons.info_outline_rounded, c.danger,
            message ?? 'Something went wrong while reading this picture.');
    }
  }

  Widget _note(BuildContext context, IconData icon, Color color, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      ],
    );
  }
}

class _LanguageMenu extends StatelessWidget {
  const _LanguageMenu({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final current = OcrLanguage.byId(value);
    return PopupMenuButton<String>(
      tooltip: 'Language of the text',
      onSelected: onChanged,
      constraints: const BoxConstraints(maxHeight: 420),
      itemBuilder: (_) => [
        for (final l in OcrLanguage.all)
          PopupMenuItem(
            value: l.id,
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: l.id == value
                      ? Icon(Icons.check_rounded, size: 18, color: c.accent)
                      : null,
                ),
                Text(l.label),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.translate_rounded, size: 15, color: c.inkMuted),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                value == 'auto' ? 'Auto' : current.label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 16, color: c.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _InsightChip extends StatelessWidget {
  const _InsightChip({required this.insight, required this.onTap});
  final Insight insight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icon = switch (insight.kind) {
      InsightKind.link => Icons.link_rounded,
      InsightKind.email => Icons.alternate_email_rounded,
      InsightKind.phone => Icons.call_rounded,
    };
    final verb = switch (insight.kind) {
      InsightKind.link => 'Open link',
      InsightKind.email => 'Write email',
      InsightKind.phone => 'Call',
    };
    return Tooltip(
      message: '$verb: ${insight.value}',
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.pill),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: c.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  insight.value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
