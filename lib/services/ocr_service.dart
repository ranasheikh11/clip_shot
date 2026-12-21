import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../utils/platform_info.dart';
import 'ocr_languages.dart';
import 'web_bridge.dart';

enum OcrStatus { ok, empty, unavailable, failed }

class OcrResult {
  const OcrResult(this.status, {this.text = '', this.message, this.confidence});

  final OcrStatus status;
  final String text;

  /// A human-readable explanation when [status] isn't ok/empty.
  final String? message;

  /// 0..1 when the engine reports it (Apple Vision).
  final double? confidence;

  bool get hasText => text.trim().isNotEmpty;
}

/// On-device text recognition.
///
///  macOS   → Vision (VNRecognizeTextRequest)      — macos/Runner/OcrHandler.swift
///  Windows → Windows.Media.Ocr                    — windows/runner/ocr_channel.cpp
///  Linux   → `tesseract` command line (apt install tesseract-ocr)
///  Web     → Tesseract.js, loaded on demand in the browser
///
/// Images never leave the device (the web build downloads the OCR engine and
/// language data once, but the picture itself stays in the tab).
class OcrService {
  static const MethodChannel _channel = MethodChannel('com.snapocr/ocr');

  static Future<OcrResult> recognize(
    Uint8List png, {
    String language = 'auto',
  }) async {
    final lang = OcrLanguage.byId(language);
    try {
      if (kIsWeb) return await _web(png, lang);
      if (PlatformInfo.isMac || PlatformInfo.isWindows) return await _native(png, lang);
      if (PlatformInfo.isLinux) return await _tesseractCli(png, lang);
      return const OcrResult(OcrStatus.unavailable,
          message: 'Text recognition isn\'t available on this platform.');
    } catch (e) {
      debugPrint('OCR error: $e');
      return OcrResult(OcrStatus.failed, message: 'Couldn\'t read this image ($e).');
    }
  }

  // ── macOS / Windows ──────────────────────────────────────────────────────

  static Future<OcrResult> _native(Uint8List png, OcrLanguage lang) async {
    final tag = PlatformInfo.isMac ? lang.vision : lang.windows;
    try {
      final Object? raw = await _channel.invokeMethod<Object>('recognizeText', {
        'imageBytes': png,
        'language': tag ?? '',
        'auto': lang.id == 'auto',
      });
      String text;
      double? confidence;
      if (raw is Map) {
        text = (raw['text'] as String?) ?? '';
        confidence = (raw['confidence'] as num?)?.toDouble();
      } else {
        text = (raw as String?) ?? '';
      }
      text = text.trim();
      return OcrResult(
        text.isEmpty ? OcrStatus.empty : OcrStatus.ok,
        text: text,
        confidence: confidence,
      );
    } on MissingPluginException {
      return const OcrResult(OcrStatus.unavailable,
          message: 'The text engine isn\'t wired up in this build.');
    } on PlatformException catch (e) {
      return OcrResult(OcrStatus.failed, message: e.message ?? e.code);
    }
  }

  // ── Linux ────────────────────────────────────────────────────────────────

  static Future<OcrResult> _tesseractCli(Uint8List png, OcrLanguage lang) async {
    final dir = await Directory.systemTemp.createTemp('clipshot_ocr_');
    try {
      final file = File(p.join(dir.path, 'input.png'));
      await file.writeAsBytes(png, flush: true);

      Future<ProcessResult> run(String code) =>
          Process.run('tesseract', [file.path, 'stdout', '-l', code, '--psm', '3']);

      final code = lang.tesseract ?? 'eng';
      var result = await run(code);
      if (result.exitCode != 0 && code != 'eng') {
        result = await run('eng'); // language pack missing → fall back
      }
      if (result.exitCode != 0) {
        return OcrResult(OcrStatus.failed,
            message: 'Tesseract couldn\'t read this image.\n${result.stderr}');
      }
      final text = (result.stdout as String).trim();
      return OcrResult(text.isEmpty ? OcrStatus.empty : OcrStatus.ok, text: text);
    } on ProcessException {
      return const OcrResult(OcrStatus.unavailable,
          message: 'Tesseract isn\'t installed. Run: sudo apt install tesseract-ocr '
              '(add tesseract-ocr-<lang> for other languages).');
    } finally {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }

  // ── Web ──────────────────────────────────────────────────────────────────

  static Future<OcrResult> _web(Uint8List png, OcrLanguage lang) async {
    try {
      final text = (await webOcr(png, lang.tesseract ?? 'eng')).trim();
      return OcrResult(text.isEmpty ? OcrStatus.empty : OcrStatus.ok, text: text);
    } catch (e) {
      return const OcrResult(OcrStatus.unavailable,
          message: 'Couldn\'t load the text engine. Check your connection and try again.');
    }
  }
}
