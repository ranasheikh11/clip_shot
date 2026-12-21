import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:screen_capturer/screen_capturer.dart';
import 'package:uuid/uuid.dart';

import '../utils/platform_info.dart';
import 'web_bridge.dart';

enum CaptureKind { region, screen, window }

class ScreenshotService {
  static const _uuid = Uuid();

  /// macOS silently hands back a wallpaper-only image without permission, so
  /// we check first. Other platforms don't gate screen capture.
  static Future<bool> hasPermission() async {
    if (!PlatformInfo.isMac) return true;
    try {
      return await ScreenCapturer.instance.isAccessAllowed();
    } catch (_) {
      return true;
    }
  }

  static Future<void> requestPermission() async {
    if (!PlatformInfo.isMac) return;
    try {
      await ScreenCapturer.instance.requestAccess();
    } catch (e) {
      debugPrint('requestAccess failed: $e');
    }
  }

  /// Captures and returns PNG bytes, or null if the user cancelled.
  static Future<Uint8List?> capture(CaptureKind kind) async {
    if (kIsWeb) return webCaptureScreen();

    final mode = switch (kind) {
      CaptureKind.region => CaptureMode.region,
      CaptureKind.screen => CaptureMode.screen,
      CaptureKind.window => CaptureMode.window,
    };
    File? file;
    try {
      final tmp = await getTemporaryDirectory();
      file = File(p.join(tmp.path, 'clipshot_${_uuid.v4()}.png'));
      final data = await ScreenCapturer.instance.capture(
        mode: mode,
        imagePath: file.path,
        copyToClipboard: false,
        silent: true,
      );
      if (data == null) return null;
      final path = data.imagePath ?? file.path;
      final f = File(path);
      if (!await f.exists()) return null;
      final bytes = await f.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (e) {
      debugPrint('Screenshot capture error: $e');
      return null;
    } finally {
      // Never leave screenshots lying around in the temp folder.
      try {
        if (file != null && await file.exists()) await file.delete();
      } catch (_) {}
    }
  }
}
