import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htram_monitor/ble/permissions.dart';
import 'package:htram_monitor/data/models.dart';
import 'package:htram_monitor/features/device/device_controller.dart';
import 'package:htram_monitor/features/history/chart_data.dart';

import 'fakes.dart';

const t0 = 1798000000;
List<int> block(int n) => [for (var i = 0; i < 16; i++) t0 + (n * 16 + i) * 60];

Measurement at(int seconds, int co2) => Measurement(
  deviceId: 'id',
  timeUtc: DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
  source: MeasurementSource.history,
  co2: co2,
  temperature: 20,
  humidity: 45,
);

void main() {
  group('загрузка памяти датчика', () {
    HistoryProgress run(FakeLink link, FakeStorage storage, {bool tap = true}) {
      late HistoryProgress result;
      fakeAsync((async) {
        final c = DeviceController(
          storage: storage,
          transport: FakeTransport(link),
          permissions: BlePermissions(),
        );
        c.connect('id', 'HTRAM');
        async.elapse(const Duration(seconds: 3));
        if (tap) c.downloadHistory();
        async.elapse(const Duration(minutes: 2));
        result = c.history!;
        c.dispose();
        async.flushMicrotasks();
      });
      return result;
    }

    test('читает до пустого блока', () {
      final storage = FakeStorage();
      final h = run(FakeLink()..blocks = List.generate(100, block), storage);
      expect(h.outcome, HistoryOutcome.complete);
      expect(h.received, 1600);
      expect(storage.history, hasLength(1600));
    });

    test('молчание датчика — неполная загрузка, а не конец данных', () {
      final h = run(
        FakeLink()
          ..blocks = List.generate(100, block)
          ..silentAt = FakeLink.ringStart + 56 * 0x80,
        FakeStorage(),
      );
      expect(h.outcome, HistoryOutcome.timeout);
      expect(h.received, 896);
    });

    test('после первой загрузки новое дочитывается само', () {
      final storage = FakeStorage();
      run(FakeLink()..blocks = List.generate(100, block), storage);
      final link = FakeLink()..blocks = List.generate(103, block);
      final h = run(link, storage, tap: false);
      expect(h.outcome, HistoryOutcome.complete);
      expect(h.added, 48);
      expect(link.reads, hasLength(5)); // последний старый, 3 новых, пустой
    });

    test('память датчика изменилась — чтение с начала', () {
      final storage = FakeStorage();
      run(FakeLink()..blocks = List.generate(100, block), storage);
      final h = run(
        FakeLink()..blocks = [for (var i = 500; i < 510; i++) block(i)],
        storage,
        tap: false,
      );
      expect(h.outcome, HistoryOutcome.complete);
      expect(h.added, 160);
    });

    test('без первой ручной загрузки сама не начинается', () {
      final link = FakeLink()..blocks = [block(0)];
      fakeAsync((async) {
        final c = DeviceController(
          storage: FakeStorage(),
          transport: FakeTransport(link),
          permissions: BlePermissions(),
        );
        c.connect('id', 'HTRAM');
        async.elapse(const Duration(seconds: 30));
        expect(link.reads, isEmpty);
        c.dispose();
        async.flushMicrotasks();
      });
    });
  });

  test('значения прогрева не считаются измерениями', () {
    expect(at(t0, 600).isPlausible, isTrue);
    expect(at(t0, 65534).isPlausible, isFalse);
  });

  group('график', () {
    test('ось не растягивает шаг датчика в 50 ppm', () {
      final a = valueAxis([1100, 1150], minSpan: 200);
      expect((a.min, a.max, a.step), (1000, 1250, 50));
      final t = valueAxis([25, 25], minSpan: 4);
      expect((t.min, t.max, t.step), (23, 27, 1));
    });

    test('разрыв там, где данных не было', () {
      final s = buildSpots([
        at(t0, 600),
        at(t0 + 60, 600),
        at(t0 + 3600, 700),
      ], (m) => m.co2.toDouble());
      expect(s.map((p) => p.isNull()), [false, false, true, false]);
    });

    test('увеличение показывает подробности участка', () {
      final data = [
        for (var i = 0; i < 40000; i++) at(t0 + i * 60, 600 + i % 7),
      ];
      double y(Measurement m) => m.co2.toDouble();
      final all = buildSpots(data, y);
      expect(all.length, lessThanOrEqualTo(401));
      const from = (t0 + 600000) * 1000;
      final hour = buildSpots(data, y, minX: from, maxX: from + 3600000);
      // 61 запись участка и по одной соседней с каждой стороны.
      expect(hour, hasLength(63));
      expect(hour.first.x, lessThan(from));
      expect(hour.last.x, greaterThan(from + 3600000));
    });

    test('не больше шести меток времени', () {
      for (final h in [0.2, 1, 5, 24, 168, 720, 9000]) {
        expect(h * 3600000 / timeStep(h * 3600000), lessThanOrEqualTo(6));
      }
    });
  });
}
