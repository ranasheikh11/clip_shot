import 'package:flutter/material.dart';

import '../services/ocr_languages.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import '../utils/text_insights.dart';

enum OcrPhase { reading, done, empty, unavailable, failed }

enum TidyAction { joinLines, removeBlank, trimSpaces, upper, lower }

/// Right-hand inspector panel in the editor for extracted text.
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
        color: c.sidebar,
        border: Border(left: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('Extracted text', style: theme.textTheme.titleMedium),
                ),
                _LanguageMenu(value: languageId, onChanged: onLanguageChanged),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _Status(phase: phase, message: message, confidence: confidence),
          ),

          // ── Editable text ──
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(Radii.control + 1),
                  border: Border.all(color: c.line),
                ),
                child: TextField(
                  controller: controller,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  style: TextStyle(fontSize: 13, height: 1.55, color: c.ink),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.all(12),
                    hintText: phase == OcrPhase.reading
                        ? ''
                        : 'Recognized text appears here and can be edited before copying.',
                    hintStyle: TextStyle(fontSize: 12.5, color: c.inkMuted),
                  ),
                ),
              ),
            ),
          ),

          // ── Detected links / emails / numbers ──
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final found = TextInsights.find(value.text);
              if (found.isEmpty) return const SizedBox(height: 10);
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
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
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              children: [
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final words = TextInsights.wordCount(value.text);
                    return Text(
                      words == 0 ? '' : Formatters.plural(words, 'word'),
                      style: TextStyle(
                        fontSize: 12,
                        color: c.inkMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );
                  },
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Re-run OCR',
                  onPressed: phase == OcrPhase.reading ? null : onRescan,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                ),
                PopupMenuButton<TidyAction>(
                  tooltip: 'Format text',
                  onSelected: onTidy,
                  icon: Icon(Icons.text_format_rounded, size: 18, color: c.inkMuted),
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
                  builder: (context, value, _) => SizedBox(
                    height: 32,
                    child: FilledButton.icon(
                      onPressed: value.text.trim().isEmpty ? null : onCopy,
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('Copy text'),
                    ),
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
    final style = TextStyle(fontSize: 12, color: c.inkMuted);

    switch (phase) {
      case OcrPhase.reading:
        return Row(children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.8, color: c.accent),
          ),
          const SizedBox(width: 8),
          Text('Recognizing text…', style: style),
        ]);
      case OcrPhase.done:
        final pct = confidence == null ? null : (confidence! * 100).round();
        return Row(children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: c.success, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              pct == null ? PlatformInfo.ocrEngineName : '$pct% confidence',
              style: style,
            ),
          ),
        ]);
      case OcrPhase.empty:
        return _note(
          context,
          Icons.search_off_rounded,
          c.inkMuted,
          'No text detected. Try cropping closer or changing the language.',
        );
      case OcrPhase.unavailable:
      case OcrPhase.failed:
        return _note(
          context,
          Icons.error_outline_rounded,
          c.danger,
          message ?? 'Text recognition failed.',
        );
    }
  }

  Widget _note(BuildContext context, IconData icon, Color color, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 7),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12, color: context.colors.inkMuted))),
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
      tooltip: 'OCR language',
      onSelected: onChanged,
      constraints: const BoxConstraints(maxHeight: 420),
      itemBuilder: (_) => [
        for (final l in OcrLanguage.all)
          PopupMenuItem(
            value: l.id,
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: l.id == value
                      ? Icon(Icons.check_rounded, size: 16, color: c.accent)
                      : null,
                ),
                Text(l.label),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Radii.control - 1),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                value == 'auto' ? 'Auto' : current.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.ink),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 15, color: c.inkMuted),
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
      InsightKind.email => 'Compose email',
      InsightKind.phone => 'Call',
    };
    return Tooltip(
      message: '$verb: ${insight.value}',
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: c.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: c.inkMuted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  insight.value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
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
