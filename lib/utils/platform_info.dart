import 'package:flutter/foundation.dart';

/// Small, web-safe platform helpers (dart:io's Platform throws on the web).
abstract final class PlatformInfo {
  static bool get isWeb => kIsWeb;
  static bool get isMac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
  static bool get isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  static bool get isLinux =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;
  static bool get isDesktop => isMac || isWindows || isLinux;

  /// Label for the global capture shortcut, in the platform's own idiom.
  static String get captureShortcut => isMac ? '⌃⇧S' : 'Ctrl+Shift+S';

  /// Label for the "primary modifier" (⌘ on macOS, Ctrl elsewhere).
  static String get modifierLabel => isMac ? '⌘' : 'Ctrl';

  /// Name of the OCR engine this build uses, shown in Settings.
  static String get ocrEngineName {
    if (isWeb) return 'Tesseract.js (in your browser)';
    if (isMac) return 'Apple Vision';
    if (isWindows) return 'Windows OCR';
    if (isLinux) return 'Tesseract';
    return 'Unavailable';
  }
}
