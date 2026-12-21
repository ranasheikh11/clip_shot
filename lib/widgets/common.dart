import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/capture_item.dart';
import '../theme/app_theme.dart';

/// The app icon with crisp native macOS corner proportion.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.asset(
        'assets/main_app_icon.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// Flat, crisp hairline keyboard cap (e.g. ⌃ ⇧ S).
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.line),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: c.inkMuted,
          height: 1.15,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Splits "⌃⇧S" / "Ctrl+Shift+S" into compact key caps.
class ShortcutKeys extends StatelessWidget {
  const ShortcutKeys(this.shortcut, {super.key});
  final String shortcut;

  @override
  Widget build(BuildContext context) {
    final parts = shortcut.contains('+')
        ? shortcut.split('+')
        : shortcut.split('').toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          KeyCap(parts[i]),
        ],
      ],
    );
  }
}

/// Subtle hairline-bordered container used for grouped settings & sections.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: c.line),
      ),
      child: child,
    );
  }
}

/// Quiet, understated empty state.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(Radii.card),
                  border: Border.all(color: c.line),
                ),
                child: Icon(icon, size: 20, color: c.inkMuted),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
              ),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A capture's picture, from memory (web) or disk (desktop).
class CaptureThumb extends StatelessWidget {
  const CaptureThumb({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
    this.cacheWidth = 640,
  });
  final CaptureItem item;
  final BoxFit fit;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget placeholder() => Container(
          color: c.surfaceAlt,
          alignment: Alignment.center,
          child: Icon(Icons.image_not_supported_outlined, color: c.inkMuted, size: 22),
        );

    if (item.imageBytes != null) {
      return Image.memory(
        item.imageBytes!,
        fit: fit,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
      );
    }
    if (!kIsWeb && item.imagePath.isNotEmpty) {
      return Image.file(
        File(item.imagePath),
        fit: fit,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => placeholder(),
      );
    }
    return placeholder();
  }
}

/// Text with the search query subtly highlighted.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    this.query = '',
    this.style,
    this.maxLines = 3,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = style ?? Theme.of(context).textTheme.bodyMedium!;
    final q = query.trim();
    if (q.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: base,
      );
    }
    final spans = <TextSpan>[];
    final lower = text.toLowerCase();
    final needle = q.toLowerCase();
    var i = 0;
    while (true) {
      final at = lower.indexOf(needle, i);
      if (at < 0) {
        spans.add(TextSpan(text: text.substring(i)));
        break;
      }
      if (at > i) spans.add(TextSpan(text: text.substring(i, at)));
      spans.add(TextSpan(
        text: text.substring(at, at + needle.length),
        style: TextStyle(
          backgroundColor: c.accent.withValues(alpha: 0.22),
          color: c.ink,
          fontWeight: FontWeight.w600,
        ),
      ));
      i = at + needle.length;
    }
    return Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
