import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'data/storage.dart';
import 'features/device/connect_screen.dart';
import 'features/device/device_controller.dart';
import 'l10n/gen/app_localizations.dart';

/// Пользовательские настройки уровня приложения (язык интерфейса).
class AppSettings extends ChangeNotifier {
  AppSettings(this.storage);
  final Storage storage;

  /// null — системный язык.
  Locale? locale;

  Future<void> load() async {
    final code = await storage.getSetting('locale');
    locale = (code == null || code == 'system') ? null : Locale(code);
  }

  Future<void> setLocale(Locale? l) async {
    locale = l;
    await storage.setSetting('locale', l?.languageCode ?? 'system');
    notifyListeners();
  }
}

/// Простое внедрение зависимостей без сторонних пакетов.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.storage,
    required this.settings,
    required this.device,
    required super.child,
  });

  final Storage storage;
  final AppSettings settings;
  final DeviceController device;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      storage != old.storage ||
      settings != old.settings ||
      device != old.device;
}

const _accent = Color(0xFFFF9D00);

ThemeData _theme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: _accent, brightness: b);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    cardTheme: const CardThemeData(margin: EdgeInsets.zero),
  );
}

class HtramApp extends StatelessWidget {
  const HtramApp({
    super.key,
    required this.storage,
    required this.settings,
    required this.device,
  });

  final Storage storage;
  final AppSettings settings;
  final DeviceController device;

  @override
  Widget build(BuildContext context) => AppScope(
    storage: storage,
    settings: settings,
    device: device,
    child: ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        locale: settings.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const ConnectScreen(),
      ),
    ),
  );
}
