import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/capture_item.dart';
import '../theme/app_theme.dart';

/// The app icon, rounded like a macOS tile.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: Image.asset(
        'assets/main_app_icon.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// A little keyboard key, e.g. ⌃ ⇧ S.
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: c.line),
        boxShadow: [BoxShadow(color: c.line, offset: const Offset(0, 1.5))],
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: c.ink,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Splits "⌃⇧S" / "Ctrl+Shift+S" into key caps.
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
          if (i > 0) const SizedBox(width: 4),
          KeyCap(parts[i]),
        ],
      ],
    );
  }
}

/// A rounded, hairline-bordered container used for settings groups etc.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20)});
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

/// Friendly "nothing here yet" block.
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
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                child: Icon(icon, size: 30, color: c.accent),
              ),
              const SizedBox(height: 18),
              Text(title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.inkMuted)),
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A capture's picture, from memory (web) or disk (desktop).
class CaptureThumb extends StatelessWidget {
  const CaptureThumb({super.key, required this.item, this.fit = BoxFit.cover, this.cacheWidth = 640});
  final CaptureItem item;
  final BoxFit fit;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget placeholder() => Container(
          color: c.surfaceAlt,
          alignment: Alignment.center,
          child: Icon(Icons.image_not_supported_outlined, color: c.inkMuted, size: 28),
        );

    if (item.imageBytes != null) {
      return Image.memory(item.imageBytes!,
          fit: fit, cacheWidth: cacheWidth, gaplessPlayback: true);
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

/// Text with the search query highlighted.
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
      return Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: base);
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
          backgroundColor: c.accentSoft,
          color: c.accent,
          fontWeight: FontWeight.w700,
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
