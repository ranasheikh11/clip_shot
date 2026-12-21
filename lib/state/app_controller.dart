import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../models/capture_item.dart';
import '../screens/capture_editor.dart';
import '../services/clipboard_service.dart';
import '../services/screenshot_service.dart';
import '../services/settings_service.dart';
import '../services/web_bridge.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import 'history_store.dart';

enum AppTab { home, history, settings }

/// Orchestrates everything that happens *around* the screen: global hotkey,
/// tray menu, hiding the window while capturing, and opening the editor.
class AppController extends ChangeNotifier with TrayListener, WindowListener {
  AppController({required this.settings, required this.history});

  final SettingsService settings;
  final HistoryStore history;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  AppTab _tab = AppTab.home;
  AppTab get tab => _tab;
  set tab(AppTab v) {
    if (_tab == v) return;
    _tab = v;
    notifyListeners();
  }

  bool _busy = false;
  bool get busy => _busy;

  bool _screenAccess = true;

  /// macOS only: false until the user grants Screen Recording.
  bool get screenAccessGranted => _screenAccess;

  bool get _desktop => PlatformInfo.isDesktop;

  // ── Lifecycle ────────────────────────────────────────────────────────────

  Future<void> init() async {
    settings.addListener(_onSettingsChanged);
    _screenAccess = await ScreenshotService.hasPermission();
    if (!_desktop) return;
    windowManager.addListener(this);
    trayManager.addListener(this);
    await _initTray();
    await _syncHotkey();
  }

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    if (_desktop) {
      windowManager.removeListener(this);
      trayManager.removeListener(this);
    }
    super.dispose();
  }

  bool _lastShortcut = true;
  void _onSettingsChanged() {
    if (_desktop && settings.globalShortcut != _lastShortcut) _syncHotkey();
  }

  Future<void> refreshPermission() async {
    final ok = await ScreenshotService.hasPermission();
    if (ok != _screenAccess) {
      _screenAccess = ok;
      notifyListeners();
    }
  }

  Future<void> openPermissionSettings() async {
    await ScreenshotService.requestPermission();
    await refreshPermission();
  }

  // ── Tray + hotkey (desktop) ──────────────────────────────────────────────

  Future<void> _initTray() async {
    try {
      await trayManager.setIcon('assets/tray_icon.png');
      await trayManager.setToolTip('ClipShot');
      await trayManager.setContextMenu(Menu(items: [
        MenuItem(key: 'region', label: 'Capture area   ${PlatformInfo.captureShortcut}'),
        MenuItem(key: 'screen', label: 'Capture full screen'),
        MenuItem(key: 'window', label: 'Capture a window'),
        MenuItem.separator(),
        MenuItem(key: 'paste', label: 'Read text from clipboard image'),
        MenuItem(key: 'history', label: 'Open history'),
        MenuItem(key: 'open', label: 'Show ClipShot'),
        MenuItem.separator(),
        MenuItem(key: 'quit', label: 'Quit ClipShot'),
      ]));
    } catch (e) {
      debugPrint('Tray init error: $e');
    }
  }

  Future<void> _syncHotkey() async {
    _lastShortcut = settings.globalShortcut;
    try {
      await hotKeyManager.unregisterAll();
      if (!settings.globalShortcut) return;
      await hotKeyManager.register(
        HotKey(
          key: PhysicalKeyboardKey.keyS,
          modifiers: [HotKeyModifier.control, HotKeyModifier.shift],
          scope: HotKeyScope.system,
        ),
        keyDownHandler: (_) => capture(CaptureKind.region),
      );
    } catch (e) {
      debugPrint('Hotkey registration error: $e');
    }
  }

  @override
  void onTrayIconMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'region':
        capture(CaptureKind.region);
      case 'screen':
        capture(CaptureKind.screen);
      case 'window':
        capture(CaptureKind.window);
      case 'paste':
        importFromClipboard();
      case 'history':
        showTab(AppTab.history);
      case 'open':
        showTab(AppTab.home);
      case 'quit':
        windowManager.destroy();
    }
  }

  @override
  void onWindowClose() async {
    // Closing the window keeps ClipShot alive in the tray.
    await windowManager.hide();
  }

  @override
  void onWindowFocus() {
    // Coming back from System Settings → re-check the permission.
    refreshPermission();
  }

  Future<void> showTab(AppTab t) async {
    tab = t;
    await _showWindow();
    // Pop any open editor so the requested tab is actually visible.
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
  }

  Future<void> _showWindow() async {
    if (!_desktop) return;
    await windowManager.show();
    await windowManager.focus();
  }

  // ── Capturing ────────────────────────────────────────────────────────────

  Future<void> capture(CaptureKind kind) async {
    if (_busy) return;
    _busy = true;
    notifyListeners();

    var wasVisible = false;
    try {
      if (PlatformInfo.isMac && !await ScreenshotService.hasPermission()) {
        _screenAccess = false;
        notifyListeners();
        await ScreenshotService.requestPermission();
        await _showWindow();
        toast('Allow Screen Recording for ClipShot in System Settings, then try again.');
        return;
      }

      if (_desktop) {
        wasVisible = await windowManager.isVisible();
        if (wasVisible) {
          // Don't photograph ourselves.
          await windowManager.hide();
          await Future<void>.delayed(const Duration(milliseconds: 280));
        }
      }

      final bytes = await ScreenshotService.capture(kind);
      if (bytes == null) {
        if (wasVisible) await _showWindow();
        return;
      }
      await _openEditor(bytes, returnToTray: !wasVisible);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Reads text from whatever image is on the clipboard.
  Future<void> importFromClipboard() async {
    if (_busy) return;
    final bytes = await ClipboardService.readImage();
    if (bytes == null) {
      await _showWindow();
      toast('There\'s no image on the clipboard. Copy one first, then try again.');
      return;
    }
    await _openEditor(bytes, returnToTray: false);
  }

  /// Pick an image file from disk.
  Future<void> importFromFile() async {
    if (_busy) return;
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Images',
          extensions: ['png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif'],
          uniformTypeIdentifiers: ['public.image'],
        ),
      ]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await _openEditor(bytes, returnToTray: false);
    } catch (e) {
      toast('Couldn\'t open that image.');
      debugPrint('Open image failed: $e');
    }
  }

  /// The picture of a saved capture, or null if it's gone.
  Future<Uint8List?> loadImageBytes(CaptureItem item) async {
    if (item.imageBytes != null) return item.imageBytes;
    if (!kIsWeb && item.imagePath.isNotEmpty) return _readFile(item.imagePath);
    return null;
  }

  /// "Save as…" for a PNG (browser download on the web).
  Future<void> saveImage(Uint8List png) async {
    final name = Formatters.fileName();
    try {
      if (kIsWeb) {
        webDownload(png, name);
        toast('Saved to your downloads');
        return;
      }
      final location = await getSaveLocation(
        suggestedName: name,
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'PNG image',
            extensions: ['png'],
            uniformTypeIdentifiers: ['public.png'],
          ),
        ],
      );
      if (location == null) return;
      await XFile.fromData(png, mimeType: 'image/png', name: name).saveTo(location.path);
      toast('Saved');
    } catch (e) {
      debugPrint('Save failed: $e');
      toast('Couldn\'t save the picture.');
    }
  }

  Future<void> openItem(CaptureItem item) async {
    final bytes = await loadImageBytes(item);
    if (bytes == null) {
      toast(kIsWeb
          ? 'The picture isn\'t kept between sessions in the browser — the text is still saved.'
          : 'That picture has gone missing from disk.');
      return;
    }
    await _openEditor(bytes, existing: item, returnToTray: false);
  }

  Future<Uint8List?> _readFile(String path) async {
    try {
      return await XFile(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Future<void> _openEditor(
    Uint8List bytes, {
    CaptureItem? existing,
    required bool returnToTray,
  }) async {
    await _showWindow();
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    // One editor at a time: replace any that's already open.
    nav.popUntil((r) => r.isFirst);

    await nav.push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, __, ___) => CaptureEditor(imageBytes: bytes, existing: existing),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    ));

    if (returnToTray && _desktop) {
      await windowManager.hide();
    }
  }

  // ── Little helpers ───────────────────────────────────────────────────────

  void toast(String message, {SnackBarAction? action, Duration? duration}) {
    final m = messengerKey.currentState;
    if (m == null) return;
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        action: action,
        duration: duration ?? const Duration(seconds: 3),
      ));
  }
}
