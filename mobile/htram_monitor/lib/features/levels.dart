import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';

/// Ориентиры для подсветки, не медицинская оценка. По SPEC пороги станут
/// пользовательскими настройками; пока они собраны здесь. Те же значения
/// используются в нативной части macOS (виджет, строка меню).
const levelGood = Color(0xFF2E9E5B);
const levelWarn = Color(0xFFE0A800);
const levelBad = Color(0xFFFF8A00);

enum HumidityLevel { veryDry, dry, comfort, humid, veryHumid }

/// Комфорт 40–60 %; 30–40 и 60–70 — пограничные; <30 и >70 — плохо.
HumidityLevel humidityLevel(int h) => switch (h) {
  < 30 => HumidityLevel.veryDry,
  < 40 => HumidityLevel.dry,
  <= 60 => HumidityLevel.comfort,
  <= 70 => HumidityLevel.humid,
  _ => HumidityLevel.veryHumid,
};

Color humidityColor(HumidityLevel l) => switch (l) {
  HumidityLevel.comfort => levelGood,
  HumidityLevel.dry || HumidityLevel.humid => levelWarn,
  HumidityLevel.veryDry || HumidityLevel.veryHumid => levelBad,
};

String humidityText(AppLocalizations l, HumidityLevel h) => switch (h) {
  HumidityLevel.veryDry => l.humVeryDry,
  HumidityLevel.dry => l.humDry,
  HumidityLevel.comfort => l.humComfort,
  HumidityLevel.humid => l.humHumid,
  HumidityLevel.veryHumid => l.humVeryHumid,
};
