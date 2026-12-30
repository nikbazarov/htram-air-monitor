import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';

/// Показатель на графиках: цвет, значение и наименьший размах оси.
enum Metric {
  co2(200),
  temperature(4),
  humidity(10);

  const Metric(this.minSpan);

  /// Меньшие колебания не растягиваются на всю высоту графика.
  final double minSpan;

  double of(Measurement m) => switch (this) {
    co2 => m.co2.toDouble(),
    temperature => m.temperature.toDouble(),
    humidity => m.humidity.toDouble(),
  };

  double ofPoint(SeriesPoint p) => switch (this) {
    co2 => p.co2,
    temperature => p.temperature,
    humidity => p.humidity,
  };

  String get unit => switch (this) {
    co2 => 'ppm',
    temperature => '°C',
    humidity => '%',
  };

  Color color(ColorScheme cs) => switch (this) {
    co2 => cs.primary,
    temperature => Colors.deepOrange,
    humidity => Colors.blue,
  };
}
