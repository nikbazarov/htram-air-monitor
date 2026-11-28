import 'package:flutter_test/flutter_test.dart';
import 'package:htram_monitor/data/time_restore.dart';

void main() {
  const epoch2021 = 1609459200; // 2021-01-01T00:00:00Z
  final sync =
      DateTime.utc(2026, 11, 28, 18, 53).millisecondsSinceEpoch ~/ 1000;
  final now = sync + 3600;

  test('серия до синхронизации сдвигается к первой синхронной записи', () {
    final ts = [
      epoch2021 + 291,
      epoch2021 + 350,
      epoch2021 + 410,
      sync,
      sync + 60,
    ];
    final r = restoreTimes(ts, nowUtcSeconds: now);
    expect(r[2], sync - 60);
    expect(r[1], sync - 120);
    expect(r[0], sync - 179);
    expect(r[3], isNull);
    expect(r[4], isNull);
  });

  test('без синхронной записи после серии ничего не меняется', () {
    final r = restoreTimes([
      epoch2021 + 60,
      epoch2021 + 120,
    ], nowUtcSeconds: now);
    expect(r, [null, null]);
  });

  test('перезапуск (скачок назад) отделяет серии', () {
    final ts = [
      epoch2021 + 1000, // серия A: за ней перезапуск, не исправляется
      epoch2021 + 1060,
      epoch2021 + 10, // серия B: перед синхронизацией
      epoch2021 + 70,
      sync,
    ];
    final r = restoreTimes(ts, nowUtcSeconds: now);
    expect(r[0], isNull);
    expect(r[1], isNull);
    expect(r[3], sync - 60);
    expect(r[2], sync - 120);
  });

  test('время из будущего не считается синхронизированным', () {
    final r = restoreTimes([epoch2021, now + 10 * 86400], nowUtcSeconds: now);
    expect(r, [null, null]);
  });

  test('реальные данные: 896 записей с 00:04:51 по 14:55:32', () {
    final last = epoch2021 + 14 * 3600 + 55 * 60 + 32;
    final r = restoreTimes([epoch2021 + 291, last, sync], nowUtcSeconds: now);
    expect(r[1], sync - 60);
    expect(r[0], sync - 60 - (last - (epoch2021 + 291)));
  });
}
