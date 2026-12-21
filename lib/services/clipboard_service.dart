import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:super_clipboard/super_clipboard.dart';

class ClipboardService {
  /// Plain text → system clipboard. Returns whether it worked.
  static Future<bool> copyText(String text) async {
    if (text.trim().isEmpty) return false;
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (e) {
      debugPrint('Clipboard text failed: $e');
      return false;
    }
  }

  /// PNG picture → system clipboard (paste into Slack, Mail, Docs…).
  static Future<bool> copyImage(Uint8List png) async {
    try {
      final clipboard = SystemClipboard.instance;
      if (clipboard == null) return false;
      final item = DataWriterItem()..add(Formats.png(png));
      await clipboard.write([item]);
      return true;
    } catch (e) {
      debugPrint('Clipboard image failed: $e');
      return false;
    }
  }

  /// An image currently on the clipboard, or null.
  static Future<Uint8List?> readImage() async {
    try {
      final clipboard = SystemClipboard.instance;
      if (clipboard == null) return null;
      final reader = await clipboard.read();
      for (final format in <FileFormat>[Formats.png, Formats.jpeg]) {
        if (!reader.canProvide(format)) continue;
        final done = Completer<Uint8List?>();
        final progress = reader.getFile(
          format,
          (file) async {
            try {
              done.complete(await file.readAll());
            } catch (_) {
              if (!done.isCompleted) done.complete(null);
            }
          },
          onError: (_) {
            if (!done.isCompleted) done.complete(null);
          },
        );
        if (progress == null) continue;
        return await done.future;
      }
    } catch (e) {
      debugPrint('Clipboard read failed: $e');
    }
    return null;
  }
}
