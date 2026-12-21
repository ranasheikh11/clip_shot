import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum AnnotationTool {
  arrow,
  line,
  rectangle,
  ellipse,
  freehand,
  highlighter,
  blur,
  text,
  step,
  crop,
}

extension AnnotationToolInfo on AnnotationTool {
  String get label => switch (this) {
        AnnotationTool.arrow => 'Arrow',
        AnnotationTool.line => 'Line',
        AnnotationTool.rectangle => 'Rectangle',
        AnnotationTool.ellipse => 'Circle',
        AnnotationTool.freehand => 'Pen',
        AnnotationTool.highlighter => 'Highlighter',
        AnnotationTool.blur => 'Blur (hide private info)',
        AnnotationTool.text => 'Text',
        AnnotationTool.step => 'Numbered step',
        AnnotationTool.crop => 'Crop',
      };

  IconData get icon => switch (this) {
        AnnotationTool.arrow => Icons.north_east_rounded,
        AnnotationTool.line => Icons.horizontal_rule_rounded,
        AnnotationTool.rectangle => Icons.crop_square_rounded,
        AnnotationTool.ellipse => Icons.circle_outlined,
        AnnotationTool.freehand => Icons.gesture_rounded,
        AnnotationTool.highlighter => Icons.border_color_rounded,
        AnnotationTool.blur => Icons.blur_on_rounded,
        AnnotationTool.text => Icons.title_rounded,
        AnnotationTool.step => Icons.looks_one_rounded,
        AnnotationTool.crop => Icons.crop_rounded,
      };

  /// Tools drawn by dragging (the rest are placed with a single tap).
  bool get isDrag => this != AnnotationTool.text && this != AnnotationTool.step;
}

/// One mark on the picture. All geometry is in **image pixels**, so marks stay
/// glued to the right spot however the window is resized, and exporting is just
/// "paint at 1:1".
class AnnotationStroke {
  AnnotationStroke({
    required this.tool,
    required this.color,
    required this.width,
    required this.unit,
    required this.points,
    this.text,
    this.number,
  });

  final AnnotationTool tool;
  final Color color;

  /// Line thickness in image pixels.
  final double width;

  /// Image-size dependent scale factor (keeps marks readable on retina shots).
  final double unit;

  /// Freehand: every point. Two-point shapes: [start, end]. Text/step: [anchor].
  final List<Offset> points;
  final String? text;
  final int? number;

  AnnotationStroke shifted(Offset by) => AnnotationStroke(
        tool: tool,
        color: color,
        width: width,
        unit: unit,
        points: points.map((p) => p + by).toList(),
        text: text,
        number: number,
      );
}

class AnnotationPainter extends CustomPainter {
  AnnotationPainter({
    required this.image,
    required this.strokes,
    this.inProgress,
    this.cropRect,
  });

  final ui.Image image;
  final List<AnnotationStroke> strokes;
  final AnnotationStroke? inProgress;

  /// Live crop selection (image space) shown as a dimmed overlay.
  final Rect? cropRect;

  Size get imageSize => Size(image.width.toDouble(), image.height.toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / image.width);
    paintContent(canvas, image, strokes);
    if (inProgress != null && inProgress!.tool != AnnotationTool.crop) {
      paintStroke(canvas, image, inProgress!);
    }
    if (cropRect != null) _paintCropOverlay(canvas, cropRect!);
    canvas.restore();
  }

  /// Picture + all committed marks, in image space. Also used for export.
  static void paintContent(
    Canvas canvas,
    ui.Image image,
    List<AnnotationStroke> strokes,
  ) {
    canvas.drawImage(
      image,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.high,
    );
    for (final s in strokes) {
      paintStroke(canvas, image, s);
    }
  }

  static void paintStroke(Canvas canvas, ui.Image image, AnnotationStroke s) {
    if (s.points.isEmpty) return;
    final paint = Paint()
      ..color = s.color
      ..strokeWidth = s.width
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    switch (s.tool) {
      case AnnotationTool.freehand:
        _freehand(canvas, s, paint);
      case AnnotationTool.line:
        if (s.points.length > 1) canvas.drawLine(s.points.first, s.points.last, paint);
      case AnnotationTool.highlighter:
        _highlighter(canvas, s);
      case AnnotationTool.rectangle:
        if (s.points.length > 1) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromPoints(s.points.first, s.points.last),
              Radius.circular(4 * s.unit),
            ),
            paint,
          );
        }
      case AnnotationTool.ellipse:
        if (s.points.length > 1) {
          canvas.drawOval(Rect.fromPoints(s.points.first, s.points.last), paint);
        }
      case AnnotationTool.arrow:
        _arrow(canvas, s, paint);
      case AnnotationTool.blur:
        _blur(canvas, image, s);
      case AnnotationTool.text:
        _text(canvas, s);
      case AnnotationTool.step:
        _step(canvas, s);
      case AnnotationTool.crop:
        break;
    }
  }

  // ── Individual marks ─────────────────────────────────────────────────────

  static void _freehand(Canvas canvas, AnnotationStroke s, Paint paint) {
    final pts = s.points;
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, s.width / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(path, paint);
  }

  /// A real highlighter: one straight, translucent, flat-ended swipe.
  static void _highlighter(Canvas canvas, AnnotationStroke s) {
    if (s.points.length < 2) return;
    final paint = Paint()
      ..color = s.color.withValues(alpha: 0.38)
      ..strokeWidth = s.width * 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;
    canvas.drawLine(s.points.first, s.points.last, paint);
  }

  static void _arrow(Canvas canvas, AnnotationStroke s, Paint paint) {
    if (s.points.length < 2) return;
    final start = s.points.first;
    final end = s.points.last;
    final length = (end - start).distance;
    if (length < 4 * s.unit) return;

    final head = math.min(s.width * 4.2 + 6 * s.unit, length * 0.6);
    final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
    final base = end - Offset(math.cos(angle), math.sin(angle)) * (head * 0.85);

    // Shaft stops at the head's base so the tip stays crisp.
    canvas.drawLine(start, base, paint);

    final left = end -
        Offset(math.cos(angle - math.pi / 7), math.sin(angle - math.pi / 7)) * head;
    final right = end -
        Offset(math.cos(angle + math.pi / 7), math.sin(angle + math.pi / 7)) * head;
    final tri = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(left.dx, left.dy)
      ..lineTo(right.dx, right.dy)
      ..close();
    canvas.drawPath(
      tri,
      Paint()
        ..color = s.color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  /// Gaussian-blurs just the covered area of the *original picture*.
  static void _blur(Canvas canvas, ui.Image image, AnnotationStroke s) {
    if (s.points.length < 2) return;
    final rect = Rect.fromPoints(s.points.first, s.points.last);
    if (rect.width < 2 || rect.height < 2) return;
    final sigma = math.max(10.0, 16 * s.unit);
    canvas.save();
    canvas.clipRect(rect);
    canvas.saveLayer(
      rect.inflate(sigma * 3),
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
    );
    canvas.drawImage(image, Offset.zero, Paint());
    canvas.restore();
    canvas.restore();
  }

  static void _text(Canvas canvas, AnnotationStroke s) {
    final value = s.text;
    if (value == null || value.isEmpty) return;
    final fontSize = (12 + s.width * 1.7) * s.unit;
    final lightText = s.color.computeLuminance() > 0.55;
    final outlineColor = lightText ? const Color(0xE6000000) : const Color(0xE6FFFFFF);

    TextPainter build(TextStyle style) => TextPainter(
          text: TextSpan(text: value, style: style),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 4000);

    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.15,
    );
    final outline = build(base.copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, fontSize * 0.16)
        ..strokeJoin = StrokeJoin.round
        ..color = outlineColor,
    ));
    final fill = build(base.copyWith(color: s.color));
    final at = s.points.first;
    outline.paint(canvas, at);
    fill.paint(canvas, at);
  }

  static void _step(Canvas canvas, AnnotationStroke s) {
    final n = s.number ?? 1;
    final radius = (9 + s.width * 1.6) * s.unit;
    final c = s.points.first;
    canvas.drawCircle(
      c,
      radius + 2 * s.unit,
      Paint()..color = const Color(0xE6FFFFFF),
    );
    canvas.drawCircle(c, radius, Paint()..color = s.color);
    final textColor = s.color.computeLuminance() > 0.6 ? const Color(0xFF1C1C1E) : Colors.white;
    final tp = TextPainter(
      text: TextSpan(
        text: '$n',
        style: TextStyle(
          color: textColor,
          fontSize: radius * 1.15,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintCropOverlay(Canvas canvas, Rect r) {
    final full = Offset.zero & imageSize;
    final dim = Path()
      ..addRect(full)
      ..addRect(r)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(dim, Paint()..color = const Color(0x99000000));
    final u = math.max(1.0, imageSize.shortestSide / 600);
    canvas.drawRect(
      r,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * u,
    );
  }

  @override
  bool shouldRepaint(covariant AnnotationPainter old) => true;
}
