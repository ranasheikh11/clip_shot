import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/app_shell.dart';
import 'services/settings_service.dart';
import 'state/app_controller.dart';
import 'state/history_store.dart';
import 'theme/app_theme.dart';

class ClipShotApp extends StatelessWidget {
  const ClipShotApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: controller.settings),
        ChangeNotifierProvider<HistoryStore>.value(value: controller.history),
        ChangeNotifierProvider<AppController>.value(value: controller),
      ],
      child: Consumer<SettingsService>(
        builder: (context, settings, _) => MaterialApp(
          title: 'ClipShot',
          debugShowCheckedModeBanner: false,
          navigatorKey: controller.navigatorKey,
          scaffoldMessengerKey: controller.messengerKey,
          theme: buildAppTheme(Brightness.light),
          darkTheme: buildAppTheme(Brightness.dark),
          themeMode: settings.themeMode,
          home: const AppShell(),
        ),
      ),
    );
  }
}
