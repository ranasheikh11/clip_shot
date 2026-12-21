import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:window_manager/window_manager.dart';

import '../models/capture_item.dart';
import '../services/clipboard_service.dart';
import '../services/ocr_service.dart';
import '../services/settings_service.dart';
import '../state/app_controller.dart';
import '../state/history_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import '../utils/text_insights.dart';
import '../widgets/annotation_painter.dart';
import '../widgets/text_panel.dart';

const _palette = <Color>[
  Color(0xFFFF3B30), // red
  Color(0xFFFF9500), // orange
  Color(0xFFFFCC00), // yellow
  Color(0xFF34C759), // green
  Color(0xFF0A84FF), // blue
  Color(0xFFAF52DE), // purple
  Color(0xFFFFFFFF), // white
  Color(0xFF1C1C1E), // near-black
];

/// Line thickness presets (multiplied by the picture's own scale).
const _widthPresets = <double>[2, 4, 7, 12];

const _toolOrder = <AnnotationTool>[
  AnnotationTool.arrow,
  AnnotationTool.rectangle,
  AnnotationTool.ellipse,
  AnnotationTool.line,
  AnnotationTool.freehand,
  AnnotationTool.highlighter,
  AnnotationTool.text,
  AnnotationTool.step,
  AnnotationTool.blur,
  AnnotationTool.crop,
];

class _Snapshot {
  _Snapshot(this.image, this.strokes);
  final ui.Image image;
  final List<AnnotationStroke> strokes;
}

/// Look at a capture: mark it up, read the text in it, copy / save / share.
class CaptureEditor extends StatefulWidget {
  const CaptureEditor({super.key, required this.imageBytes, this.existing});

  final Uint8List imageBytes;

  /// Set when re-opening something from History (no OCR is re-run).
  final CaptureItem? existing;

  @override
  State<CaptureEditor> createState() => _CaptureEditorState();
}

class _CaptureEditorState extends State<CaptureEditor> {
  late final AppController _app;
  late final SettingsService _settings;
  late final HistoryStore _store;

  // Picture + marks
  ui.Image? _image;
  ui.Image? _originalImage;
  List<AnnotationStroke> _strokes = [];
  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];
  AnnotationStroke? _inProgress;
  Rect? _cropRect;
  Offset? _cropAnchor;
  double _scale = 1;

  // Tool state
  AnnotationTool _tool = AnnotationTool.arrow;
  Color _color = _palette.first;
  int _widthIndex = 1;

  // Identity / persistence
  late final String _id;
  late final DateTime _createdAt;
  late bool _favorite;
  String _imagePath = '';
  String _savedText = '';
  bool _imageWritten = false;

  // Text
  final TextEditingController _text = TextEditingController();
  OcrPhase _phase = OcrPhase.reading;
  String? _message;
  double? _confidence;
  late String _languageId;
  Future<void>? _ocrFuture;

  bool _panelOpen = true;
  bool _busy = false;

  bool get _imageChanged =>
      _image != null && _originalImage != null && !identical(_image, _originalImage);

  double get _unit {
    final img = _image;
    if (img == null) return 1;
    return (math.min(img.width, img.height) / 600).clamp(0.8, 6.0).toDouble();
  }

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _settings = context.read<SettingsService>();
    _store = context.read<HistoryStore>();

    final e = widget.existing;
    _id = e?.id ?? const Uuid().v4();
    _createdAt = e?.createdAt ?? DateTime.now();
    _favorite = e?.favorite ?? false;
    _imagePath = e?.imagePath ?? '';
    _savedText = e?.extractedText ?? '';
    _text.text = _savedText;
    _languageId = _settings.ocrLanguage;
    _phase = e == null
        ? OcrPhase.reading
        : (e.hasText ? OcrPhase.done : OcrPhase.empty);
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  // ─── Loading & OCR ───────────────────────────────────────────────────────

  Future<void> _load() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      setState(() {
        _image = frame.image;
        _originalImage = frame.image;
      });
    } catch (e) {
      debugPrint('Could not decode image: $e');
      if (!mounted) return;
      _app.toast('That doesn\'t look like a picture I can open.');
      Navigator.of(context).pop();
      return;
    }
    if (widget.existing == null) {
      _ocrFuture = _runOcr(initial: true);
    }
  }

  Future<void> _runOcr({bool initial = false}) async {
    if (mounted) setState(() => _phase = OcrPhase.reading);

    // First pass reads the picture as captured; later passes read whatever is
    // on screen now (e.g. after a crop) without the annotations on top.
    final bytes = initial ? widget.imageBytes : await _encode(_image!, const []);
    final result = await OcrService.recognize(bytes, language: _languageId);

    if (mounted) {
      setState(() {
        _confidence = result.confidence;
        _message = result.message;
        _phase = switch (result.status) {
          OcrStatus.ok => OcrPhase.done,
          OcrStatus.empty => OcrPhase.empty,
          OcrStatus.unavailable => OcrPhase.unavailable,
          OcrStatus.failed => OcrPhase.failed,
        };
        if (result.status == OcrStatus.ok || result.status == OcrStatus.empty) {
          _text.value = TextEditingValue(text: result.text);
        }
      });
    }

    if (!initial) return;

    if (result.hasText && _settings.autoCopyText) {
      final ok = await ClipboardService.copyText(result.text);
      if (ok) {
        final words = TextInsights.wordCount(result.text);
        _app.toast('Copied ${Formatters.plural(words, 'word')} to your clipboard');
      }
    } else if (!result.hasText && result.status == OcrStatus.empty) {
      _app.toast('Couldn\'t find any text — you can still mark up the picture.');
    }

    await _persist(original: true);
  }

  // ─── Saving ──────────────────────────────────────────────────────────────

  bool _isPng(Uint8List b) =>
      b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;

  /// Writes the item to History. [original] stores the picture as captured;
  /// [imageBytes] stores an already-rendered (annotated / cropped) picture.
  Future<void> _persist({bool original = false, Uint8List? imageBytes}) async {
    if (!_settings.saveToHistory && widget.existing == null) return;

    Uint8List? toWrite = imageBytes;
    if (toWrite == null && original && !_imageWritten) {
      toWrite = _isPng(widget.imageBytes)
          ? widget.imageBytes
          : await _encode(_originalImage ?? _image!, const []);
    }
    if (toWrite != null) _imageWritten = true;

    final text = _text.text.trim();
    final stored = await _store.save(
      CaptureItem(
        id: _id,
        imagePath: _imagePath,
        extractedText: text,
        createdAt: _createdAt,
        favorite: _favorite,
      ),
      imageBytes: toWrite,
      limit: _settings.historyLimit,
    );
    _imagePath = stored.imagePath;
    _savedText = _text.text;
  }

  /// Save everything and leave. Used by Back, Esc and the system back gesture.
  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // Let a still-running first read finish so the capture is never lost.
      if (_ocrFuture != null) await _ocrFuture!.timeout(const Duration(seconds: 30));
    } catch (_) {}
    try {
      Uint8List? png;
      if (_strokes.isNotEmpty || _imageChanged) {
        png = await _encode(_image!, _strokes);
      }
      final textChanged = _text.text != _savedText;
      if (png != null || textChanged || _favorite != (widget.existing?.favorite ?? false)) {
        await _persist(imageBytes: png);
      }
    } catch (e) {
      debugPrint('Saving failed: $e');
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _discard() async {
    if (widget.existing != null) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete this capture?'),
          content: const Text('The picture and its text will be removed from your history.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep it'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.colors.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    setState(() => _busy = true);
    try {
      if (_ocrFuture != null) await _ocrFuture!.timeout(const Duration(seconds: 30));
    } catch (_) {}
    final item = _store.items.where((i) => i.id == _id);
    if (item.isNotEmpty) await _store.deleteNow(item.first);
    if (!mounted) return;
    Navigator.of(context).pop();
    _app.toast('Capture discarded');
  }

  // ─── Rendering ───────────────────────────────────────────────────────────

  Future<Uint8List> _encode(ui.Image image, List<AnnotationStroke> strokes) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    AnnotationPainter.paintContent(canvas, image, strokes);
    final picture = recorder.endRecording();
    final out = await picture.toImage(image.width, image.height);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    out.dispose();
    return data!.buffer.asUint8List();
  }

  // ─── Drawing interaction ─────────────────────────────────────────────────

  Offset _toImage(Offset local) {
    final img = _image!;
    final p = local / _scale;
    return Offset(
      p.dx.clamp(0, img.width.toDouble()).toDouble(),
      p.dy.clamp(0, img.height.toDouble()).toDouble(),
    );
  }

  double get _strokeWidth => _widthPresets[_widthIndex] * _unit;

  AnnotationStroke _newStroke(Offset at, {String? text, int? number}) => AnnotationStroke(
        tool: _tool,
        color: _color,
        width: _strokeWidth,
        unit: _unit,
        points: [at],
        text: text,
        number: number,
      );

  void _pushUndo() {
    _undo.add(_Snapshot(_image!, List.of(_strokes)));
    if (_undo.length > 80) _undo.removeAt(0);
    _redo.clear();
  }

  void _onPanStart(DragStartDetails d) {
    final p = _toImage(d.localPosition);
    setState(() {
      if (_tool == AnnotationTool.crop) {
        _cropAnchor = p;
        _cropRect = Rect.fromPoints(p, p);
      } else {
        _inProgress = _newStroke(p);
      }
    });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final p = _toImage(d.localPosition);
    setState(() {
      if (_tool == AnnotationTool.crop) {
        if (_cropAnchor != null) _cropRect = Rect.fromPoints(_cropAnchor!, p);
        return;
      }
      final s = _inProgress;
      if (s == null) return;
      if (_tool == AnnotationTool.freehand) {
        if ((s.points.last - p).distance > 0.6 * _unit) s.points.add(p);
      } else if (s.points.length == 1) {
        s.points.add(p);
      } else {
        s.points[1] = p;
      }
    });
  }

  void _onPanEnd(DragEndDetails _) {
    if (_tool == AnnotationTool.crop) {
      final r = _cropRect;
      setState(() {
        _cropRect = null;
        _cropAnchor = null;
      });
      if (r != null) _applyCrop(r);
      return;
    }
    final s = _inProgress;
    if (s == null) return;
    final big = s.points.length > 1 && (s.points.first - s.points.last).distance >= 4 * _unit;
    setState(() {
      _inProgress = null;
      if (big || (s.tool == AnnotationTool.freehand && s.points.isNotEmpty)) {
        _pushUndo();
        _strokes = [..._strokes, s];
      }
    });
  }

  Future<void> _onTapUp(TapUpDetails d) async {
    if (_busy) return;
    final p = _toImage(d.localPosition);
    if (_tool == AnnotationTool.step) {
      setState(() {
        _pushUndo();
        final n = _strokes.where((s) => s.tool == AnnotationTool.step).length + 1;
        _strokes = [..._strokes, _newStroke(p, number: n)];
      });
    } else if (_tool == AnnotationTool.text) {
      final value = await showDialog<String>(
        context: context,
        builder: (_) => const _TextEntryDialog(),
      );
      if (value == null || value.trim().isEmpty || !mounted) return;
      setState(() {
        _pushUndo();
        _strokes = [..._strokes, _newStroke(p, text: value.trim())];
      });
    }
  }

  Future<void> _applyCrop(Rect raw) async {
    final img = _image!;
    final rect = raw.intersect(Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()));
    if (rect.width < 16 || rect.height < 16) return;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      img,
      rect,
      Rect.fromLTWH(0, 0, rect.width, rect.height),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final cropped = await picture.toImage(rect.width.round(), rect.height.round());
    picture.dispose();
    if (!mounted) return;

    setState(() {
      _pushUndo();
      _image = cropped;
      _strokes = _strokes.map((s) => s.shifted(-rect.topLeft)).toList();
      _tool = AnnotationTool.arrow;
    });
    _app.toast(
      'Cropped.',
      action: SnackBarAction(label: 'Read this part', onPressed: _runOcr),
    );
  }

  void _undoAction() {
    if (_undo.isEmpty || _busy) return;
    setState(() {
      _redo.add(_Snapshot(_image!, List.of(_strokes)));
      final s = _undo.removeLast();
      _image = s.image;
      _strokes = s.strokes;
    });
  }

  void _redoAction() {
    if (_redo.isEmpty || _busy) return;
    setState(() {
      _undo.add(_Snapshot(_image!, List.of(_strokes)));
      final s = _redo.removeLast();
      _image = s.image;
      _strokes = s.strokes;
    });
  }

  // ─── Actions ─────────────────────────────────────────────────────────────

  Future<void> _copyText() async {
    final ok = await ClipboardService.copyText(_text.text);
    if (ok) _app.toast('Text copied');
  }

  Future<void> _copyImage() async {
    final png = await _encode(_image!, _strokes);
    final ok = await ClipboardService.copyImage(png);
    _app.toast(ok ? 'Picture copied — paste it anywhere' : 'Couldn\'t copy the picture here.');
  }

  Future<void> _saveAs() async {
    final png = await _encode(_image!, _strokes);
    await _app.saveImage(png);
  }

  Future<void> _openInsight(Insight insight) async {
    final uri = insight.uri;
    if (uri == null) {
      _app.toast('That doesn\'t look like something I can open.');
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _app.toast('Couldn\'t open that.');
    }
  }

  void _tidy(TidyAction action) {
    final t = _text.text;
    final next = switch (action) {
      TidyAction.joinLines => TextInsights.joinLines(t),
      TidyAction.removeBlank => TextInsights.removeBlankLines(t),
      TidyAction.trimSpaces => TextInsights.trimSpaces(t),
      TidyAction.upper => t.toUpperCase(),
      TidyAction.lower => t.toLowerCase(),
    };
    _text.value = TextEditingValue(text: next);
  }

  void _setLanguage(String id) {
    setState(() => _languageId = id);
    _settings.setOcrLanguage(id);
    _runOcr();
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mod = PlatformInfo.isMac;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Focus(
          autofocus: true,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): _finish,
              SingleActivator(LogicalKeyboardKey.keyZ, meta: mod, control: !mod): _undoAction,
              SingleActivator(LogicalKeyboardKey.keyZ, meta: mod, control: !mod, shift: true):
                  _redoAction,
              SingleActivator(LogicalKeyboardKey.keyC, meta: mod, control: !mod, shift: true):
                  _copyText,
              SingleActivator(LogicalKeyboardKey.keyS, meta: mod, control: !mod): _saveAs,
            },
            child: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final wide = box.maxWidth >= 900;
                      final panel = _buildPanel();
                      if (wide) {
                        return Row(
                          children: [
                            Expanded(child: _buildStage()),
                            if (_panelOpen) SizedBox(width: 380, child: panel),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          Expanded(child: _buildStage()),
                          if (_panelOpen)
                            SizedBox(height: math.min(320, box.maxHeight * 0.48), child: panel),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);

    Widget bar = Container(
      height: 58,
      padding: EdgeInsets.only(left: PlatformInfo.isMac ? 82 : 12, right: 12),
      decoration: BoxDecoration(
        color: c.canvas,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Tooltip(
            message: 'Save & go back (Esc)',
            child: TextButton.icon(
              onPressed: _busy ? null : _finish,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Back'),
              style: TextButton.styleFrom(foregroundColor: c.ink),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.existing == null ? 'New capture' : 'From your history',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  Formatters.friendlyTime(_createdAt),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
              ),
            ),
          IconButton(
            tooltip: _favorite ? 'Remove from favourites' : 'Add to favourites',
            onPressed: () => setState(() => _favorite = !_favorite),
            icon: Icon(
              _favorite ? Icons.star_rounded : Icons.star_outline_rounded,
              color: _favorite ? const Color(0xFFF5A524) : null,
            ),
          ),
          IconButton(
            tooltip: 'Delete this capture',
            onPressed: _busy ? null : _discard,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          const SizedBox(width: 4),
          OutlinedButton.icon(
            onPressed: _image == null ? null : _copyImage,
            icon: const Icon(Icons.image_outlined, size: 18),
            label: const Text('Copy picture'),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _image == null ? null : _saveAs,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Save…'),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: _panelOpen ? 'Hide text' : 'Show text',
            onPressed: () => setState(() => _panelOpen = !_panelOpen),
            icon: Icon(
              Icons.view_sidebar_rounded,
              color: _panelOpen ? c.accent : null,
            ),
          ),
        ],
      ),
    );

    if (PlatformInfo.isDesktop) bar = DragToMoveArea(child: bar);
    return bar;
  }

  Widget _buildPanel() {
    return TextPanel(
      controller: _text,
      phase: _phase,
      message: _message,
      confidence: _confidence,
      languageId: _languageId,
      onLanguageChanged: _setLanguage,
      onRescan: _image == null ? () {} : _runOcr,
      onCopy: _copyText,
      onTidy: _tidy,
      onOpenInsight: _openInsight,
    );
  }

  Widget _buildStage() {
    final c = context.colors;
    return Container(
      color: c.stage,
      child: LayoutBuilder(
        builder: (context, box) {
          return Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 88, 28, 28),
                  child: _image == null
                      ? Center(child: CircularProgressIndicator(color: c.accent))
                      : LayoutBuilder(builder: (context, area) => _buildCanvas(area)),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Center(child: _buildToolbar(box.maxWidth - 32)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCanvas(BoxConstraints area) {
    final img = _image!;
    final iw = img.width.toDouble();
    final ih = img.height.toDouble();
    if (area.maxWidth <= 0 || area.maxHeight <= 0) return const SizedBox.shrink();

    _scale = math.min(math.min(area.maxWidth / iw, area.maxHeight / ih), 2.0);
    final w = iw * _scale;
    final h = ih * _scale;
    final isDrag = _tool.isDrag;

    return Center(
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), blurRadius: 28, offset: Offset(0, 10)),
            BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: MouseRegion(
            cursor: _tool == AnnotationTool.text
                ? SystemMouseCursors.text
                : SystemMouseCursors.precise,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: isDrag && !_busy ? _onPanStart : null,
              onPanUpdate: isDrag && !_busy ? _onPanUpdate : null,
              onPanEnd: isDrag && !_busy ? _onPanEnd : null,
              onTapUp: _onTapUp,
              child: CustomPaint(
                size: Size(w, h),
                painter: AnnotationPainter(
                  image: img,
                  strokes: _strokes,
                  inProgress: _inProgress,
                  cropRect: _cropRect,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Toolbar ─────────────────────────────────────────────────────────────

  Widget _buildToolbar(double maxWidth) {
    final c = context.colors;
    final usesColor = _tool != AnnotationTool.blur && _tool != AnnotationTool.crop;
    final usesWidth = usesColor;

    Widget divider() => Container(
          width: 1,
          height: 22,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          color: c.line,
        );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(maxWidth, 200)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: c.line),
          boxShadow: const [
            BoxShadow(color: Color(0x1F000000), blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final t in _toolOrder) _toolButton(t),
              if (usesColor) ...[
                divider(),
                for (final col in _palette) _swatch(col),
              ],
              if (usesWidth) ...[
                divider(),
                for (var i = 0; i < _widthPresets.length; i++) _widthButton(i),
              ],
              divider(),
              _iconAction(Icons.undo_rounded, 'Undo', _undo.isEmpty ? null : _undoAction),
              _iconAction(Icons.redo_rounded, 'Redo', _redo.isEmpty ? null : _redoAction),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolButton(AnnotationTool tool) {
    final c = context.colors;
    final selected = _tool == tool;
    return Tooltip(
      message: tool.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _tool = tool),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 34,
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: selected ? c.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(tool.icon, size: 19, color: selected ? c.accent : c.inkMuted),
        ),
      ),
    );
  }

  Widget _swatch(Color color) {
    final c = context.colors;
    final selected = _color == color;
    return Tooltip(
      message: 'Colour',
      child: GestureDetector(
        onTap: () => setState(() => _color = color),
        child: Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: selected ? c.accent : Colors.transparent, width: 2),
          ),
          child: Container(
            width: 17,
            height: 17,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: c.line),
            ),
          ),
        ),
      ),
    );
  }

  Widget _widthButton(int index) {
    final c = context.colors;
    final selected = _widthIndex == index;
    final dot = 4.0 + index * 3.0;
    return Tooltip(
      message: 'Thickness',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _widthIndex = index),
        child: Container(
          width: 28,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(
              color: selected ? c.accent : c.inkMuted,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconAction(IconData icon, String tooltip, VoidCallback? onTap) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 19),
    );
  }
}

class _TextEntryDialog extends StatefulWidget {
  const _TextEntryDialog();

  @override
  State<_TextEntryDialog> createState() => _TextEntryDialogState();
}

class _TextEntryDialogState extends State<_TextEntryDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add a note'),
      content: SizedBox(
        width: 340,
        child: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'What should it say?'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
