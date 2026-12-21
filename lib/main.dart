import 'package:flutter/material.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'services/db_bootstrap.dart';
import 'services/history_repository.dart';
import 'services/settings_service.dart';
import 'state/app_controller.dart';
import 'state/history_store.dart';
import 'utils/platform_info.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // SQLite via FFI on desktop; a no-op on the web.
  await initDatabaseFactory();

  final settings = await SettingsService.load();
  final history = HistoryStore(HistoryRepository.create());
  await history.load();
  final controller = AppController(settings: settings, history: history);

  if (PlatformInfo.isDesktop) {
    await windowManager.ensureInitialized();
    final options = WindowOptions(
      size: const Size(1180, 780),
      minimumSize: const Size(760, 560),
      center: true,
      title: 'ClipShot',
      // macOS: let our own sidebar run edge to edge, keep the traffic lights.
      titleBarStyle: PlatformInfo.isMac ? TitleBarStyle.hidden : TitleBarStyle.normal,
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.show();
      await windowManager.focus();
      await windowManager.setPreventClose(true);
    });
    // Clear hotkeys left over from a previous (hot-restarted) session.
    await hotKeyManager.unregisterAll();
  }

  await controller.init();
  runApp(ClipShotApp(controller: controller));
}
