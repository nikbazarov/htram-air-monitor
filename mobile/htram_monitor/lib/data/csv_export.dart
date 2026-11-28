import 'models.dart';

/// CSV: время в UTC (ISO 8601 с `Z`), источник явно указан.
String measurementsToCsv(List<Measurement> list) {
  final b = StringBuffer(
    'timestamp_utc,device_id,source,co2_ppm,temperature_c,humidity_pct,'
    'battery_0_4,charging,time_restored,device_clock_utc\r\n',
  );
  for (final m in list) {
    b
      ..write(m.timeUtc.toIso8601String())
      ..write(',')
      ..write(_esc(m.deviceId))
      ..write(',')
      ..write(m.source.name)
      ..write(',')
      ..write(m.co2)
      ..write(',')
      ..write(m.temperature)
      ..write(',')
      ..write(m.humidity)
      ..write(',')
      ..write(m.battery ?? '')
      ..write(',')
      ..write(m.charging == null ? '' : (m.charging! ? 1 : 0))
      ..write(',')
      ..write(m.timeRestored ? 1 : 0)
      ..write(',')
      ..write(
        m.deviceTs == null
            ? ''
            : DateTime.fromMillisecondsSinceEpoch(
                m.deviceTs! * 1000,
                isUtc: true,
              ).toIso8601String(),
      )
      ..write('\r\n');
  }
  return b.toString();
}

String _esc(String s) =>
    s.contains(RegExp(r'[",\r\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
