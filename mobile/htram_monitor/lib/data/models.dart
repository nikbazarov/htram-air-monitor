/// Источник измерения: ответ на live-опрос или запись из памяти датчика.
enum MeasurementSource { live, history }

class Measurement {
  const Measurement({
    required this.deviceId,
    required this.timeUtc,
    required this.source,
    required this.co2,
    required this.temperature,
    required this.humidity,
    this.battery,
    this.charging,
    this.deviceTs,
    this.timeRestored = false,
  });

  final String deviceId;
  final DateTime timeUtc;
  final MeasurementSource source;
  final int co2;
  final int temperature;
  final int humidity;

  /// Только для live: 0…4.
  final int? battery;
  final bool? charging;

  /// Только для history: исходная метка часов датчика, секунды.
  final int? deviceTs;

  /// Дата пересчитана из сдвига часов датчика (приблизительно).
  final bool timeRestored;

  /// Пока датчик прогревается, он отдаёт служебные значения
  /// (65534 ppm, −127 °C, 254 %) — это не измерения.
  bool get isPlausible =>
      co2 > 0 && co2 < 60000 && temperature > -100 && humidity <= 100;

  Map<String, Object?> toRow() => {
    'device_id': deviceId,
    'ts': timeUtc.millisecondsSinceEpoch,
    'source': source.name,
    'co2': co2,
    'temperature': temperature,
    'humidity': humidity,
    'battery': battery,
    'charging': charging == null ? null : (charging! ? 1 : 0),
    'device_ts': deviceTs,
    'time_restored': timeRestored ? 1 : 0,
  };

  static Measurement fromRow(Map<String, Object?> r) => Measurement(
    deviceId: r['device_id']! as String,
    timeUtc: DateTime.fromMillisecondsSinceEpoch(r['ts']! as int, isUtc: true),
    source: MeasurementSource.values.byName(r['source']! as String),
    co2: r['co2']! as int,
    temperature: r['temperature']! as int,
    humidity: r['humidity']! as int,
    battery: r['battery'] as int?,
    charging: r['charging'] == null ? null : r['charging'] == 1,
    deviceTs: r['device_ts'] as int?,
    timeRestored: r['time_restored'] == 1,
  );
}

/// Усреднённая точка для мини-графиков.
class SeriesPoint {
  const SeriesPoint(this.ms, this.co2, this.temperature, this.humidity);
  final double ms;
  final double co2;
  final double temperature;
  final double humidity;
}

class SavedDevice {
  const SavedDevice({
    required this.id,
    required this.name,
    this.alias,
    this.lastConnectedUtc,
  });

  final String id;

  /// Имя из рекламы BLE, например `HTRAM-…`.
  final String name;

  /// Пользовательское имя.
  final String? alias;
  final DateTime? lastConnectedUtc;

  String get displayName =>
      (alias != null && alias!.trim().isNotEmpty) ? alias! : name;
}
