import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htram_monitor/protocol/htram_protocol.dart';

List<int> hex(String s) => [
  for (final p in s.trim().split(RegExp(r'\s+'))) int.parse(p, radix: 16),
];

/// Кадр ответа с заданным вариантом CRC (для имитации устройства).
Uint8List response(
  int cmd,
  List<int> body, {
  Crc16Variant crc = Crc16Variant.legacy,
}) {
  final len = 2 + body.length + 3;
  final pre = [0x7B, 0x41, len >> 8, len & 0xFF, cmd >> 8, cmd & 0xFF, ...body];
  final c = crc16(pre, variant: crc);
  return Uint8List.fromList([...pre, c >> 8, c & 0xFF, 0x7D]);
}

void main() {
  group('crc16', () {
    test('известный пакет live-запроса из README', () {
      expect(Commands.realtime(), hex('7b 41 00 07 40 44 02 00 fc 3e 7d'));
    });

    test('стандартная таблица совпадает с CRC-16/BUYPASS', () {
      // Контрольное значение CRC-16/BUYPASS для "123456789".
      expect(
        crc16('123456789'.codeUnits, variant: Crc16Variant.standard),
        0xFEE8,
      );
    });

    test('legacy и standard различаются только на индексах 68–71', () {
      expect(
        crc16([0x44]),
        isNot(crc16([0x44], variant: Crc16Variant.standard)),
      );
      expect(crc16([0x10]), crc16([0x10], variant: Crc16Variant.standard));
    });
  });

  group('commands', () {
    test('timeSync: 01 YY MM DD hh mm ss в UTC', () {
      final p = Commands.timeSync(DateTime.utc(2026, 11, 28, 21, 5, 9));
      expect(p.sublist(0, 4), [0x7B, 0x41, 0x00, 0x0C]);
      expect(p.sublist(4, 13), [0x22, 0x42, 0x01, 26, 11, 28, 21, 5, 9]);
      expect(p.last, 0x7D);
    });

    test('звук тревоги: чтение, включение, выключение', () {
      expect(
        Commands.alarmSoundGet(),
        hex('7b 41 00 07 26 23 01 00 09 c0 7d'),
      );
      expect(
        Commands.alarmSoundSet(true),
        hex('7b 41 00 09 26 43 01 00 00 01 2b 66 7d'),
      );
      expect(
        Commands.alarmSoundSet(false),
        hex('7b 41 00 09 26 43 01 00 00 00 ab 63 7d'),
      );
    });

    test('historyBlock требует 4 байта адреса', () {
      expect(() => Commands.historyBlock([1, 2]), throwsArgumentError);
      expect(Commands.historyBlock(historyStartAddress).sublist(4, 11), [
        0x20,
        0x93,
        0x01,
        0xFF,
        0xFF,
        0xFF,
        0xFF,
      ]);
    });
  });

  group('FrameAssembler', () {
    final live = response(0x4144, [0x00, 0x02, 0x58, 0x13, 0x28, 0x04, 0x01]);

    test('целый кадр', () {
      final f = FrameAssembler().add(live);
      expect(f, hasLength(1));
      expect(f.single.command, 0x4144);
    });

    test('фрагментация по одному байту', () {
      final a = FrameAssembler();
      final out = <Frame>[];
      for (final b in live) {
        out.addAll(a.add([b]));
      }
      expect(out, hasLength(1));
    });

    test('два кадра и мусор в одном уведомлении', () {
      final a = FrameAssembler();
      final out = a.add([0x00, 0x11, ...live, 0x55, ...live]);
      expect(out, hasLength(2));
      expect(a.droppedBytes, 3);
    });

    test('повреждённый CRC отбрасывается, следующий кадр принимается', () {
      final bad = Uint8List.fromList(live)..[8] ^= 0xFF;
      final a = FrameAssembler();
      final out = a.add([...bad, ...live]);
      expect(out, hasLength(1));
      expect(a.crcErrors, greaterThan(0));
    });

    test('стандартный вариант CRC тоже принимается', () {
      // Тело подобрано так, чтобы legacy и standard давали разный CRC.
      final body = [0x00, 0x02, 0x58, 0x13, 0x28, 0x04, 0x01];
      final std = response(0x4144, body, crc: Crc16Variant.standard);
      final leg = response(0x4144, body);
      final a = FrameAssembler();
      expect(a.add(std), hasLength(1));
      if (std[std.length - 3] != leg[leg.length - 3] ||
          std[std.length - 2] != leg[leg.length - 2]) {
        expect(a.lastCrcVariant, Crc16Variant.standard);
      }
    });

    test('короткий кадр ждёт продолжения', () {
      final a = FrameAssembler();
      expect(a.add(live.sublist(0, 5)), isEmpty);
      expect(a.add(live.sublist(5)), hasLength(1));
    });

    test('len как полная длина кадра (вариант из README)', () {
      final a = FrameAssembler();
      final f = a.add(
        hex('7b 41 00 0c 74 58 01 01 00')..addAll(() {
          final c = crc16(hex('7b 41 00 0c 74 58 01 01 00'));
          return [c >> 8, c & 0xFF, 0x7D];
        }()),
      );
      expect(f, hasLength(1));
      expect(f.single.command, 0x7458);
      expect(f.single.body, [1, 1, 0]);
    });

    test('буфер ограничен', () {
      final a = FrameAssembler(maxBuffer: 64);
      a.add(List.filled(1000, 0x00));
      expect(a.droppedBytes, 1000);
    });
  });

  group('decode', () {
    DeviceMessage dec(Uint8List bytes) =>
        DeviceMessage.decode(FrameAssembler().add(bytes).single);

    test('live: CO₂ BE, температура int8, влажность uint8', () {
      final m = dec(
        response(0x4144, [0x00, 0x02, 0x58, 0x13, 0x28, 0x04, 0x01]),
      ) as RealtimeMessage;
      expect(m.co2, 600);
      expect(m.temperature, 19);
      expect(m.humidity, 40);
      expect(m.battery, 4);
      expect(m.charging, isTrue);
    });

    test('live: границы int8 (0x80 = -128, 0xFF = -1, 0x7F = 127)', () {
      int t(int b) => (dec(
        response(0x4144, [0, 0, 0, b, 0, 0, 0]),
      ) as RealtimeMessage).temperature;
      expect(t(0x80), -128);
      expect(t(0xFF), -1);
      expect(t(0x7F), 127);
    });

    test('live: влажность > 127 остаётся положительной', () {
      final m =
          dec(response(0x4144, [0, 0, 0, 0, 0xC8, 0, 0])) as RealtimeMessage;
      expect(m.humidity, 200);
    });

    test('live: короткое тело → Malformed', () {
      expect(dec(response(0x4144, [0, 1, 2])), isA<MalformedMessage>());
    });

    List<int> rec(int ts, int co2, int t, int h) => [
      ts >> 24 & 0xFF,
      ts >> 16 & 0xFF,
      ts >> 8 & 0xFF,
      ts & 0xFF,
      co2 >> 8,
      co2 & 0xFF,
      t & 0xFF,
      h,
    ];

    test('история: записи и следующий адрес', () {
      final m = dec(
        response(0x2193, [
          0x00,
          0x00,
          0x20,
          0x00,
          0x80,
          ...rec(1764670530, 450, -5, 45),
          ...rec(1764670590, 455, 22, 200),
        ]),
      ) as HistoryBlockMessage;
      expect(m.isLast, isFalse);
      expect(m.nextAddress, [0x00, 0x20, 0x00, 0x80]);
      expect(m.records, hasLength(2));
      expect(m.records[0].temperature, -5);
      expect(m.records[1].humidity, 200);
      expect(m.records[0].timeUtc, DateTime.utc(2025, 12, 2, 10, 15, 30));
    });

    test('история: последний блок сохраняет свои записи', () {
      final m = dec(
        response(0x2193, [
          0x00,
          0xFF,
          0xFF,
          0xFF,
          0xFF,
          ...rec(1764670530, 450, 20, 45),
        ]),
      ) as HistoryBlockMessage;
      expect(m.isLast, isTrue);
      expect(m.records, hasLength(1));
    });

    test('история: пустые ячейки и хвост учитываются отдельно', () {
      final m = dec(
        response(0x2193, [
          0x00,
          0x00,
          0x00,
          0x00,
          0x01,
          ...List.filled(8, 0xFF),
          ...rec(1764670530, 450, 20, 45),
          1,
          2,
          3,
        ]),
      ) as HistoryBlockMessage;
      expect(m.records, hasLength(1));
      expect(m.skippedRecords, 1);
      expect(m.trailingBytes, 3);
    });

    test('звук тревоги: состояние, подтверждение, неверное тело', () {
      final on = dec(response(0x2723, [1, 0, 0, 1])) as AlarmSoundMessage;
      final off = dec(response(0x2723, [1, 0, 0, 0])) as AlarmSoundMessage;
      expect(on.enabled, isTrue);
      expect(off.enabled, isFalse);
      expect(dec(response(0x2743, [1])), isA<AlarmSoundSetAckMessage>());
      expect(dec(response(0x2723, [1, 0, 0])), isA<MalformedMessage>());
      expect(dec(response(0x2723, [1, 0, 0, 7])), isA<MalformedMessage>());
    });

    test('подтверждение времени и неизвестный код', () {
      expect(dec(response(0x2342, [0x00])), isA<TimeSyncAckMessage>());
      expect(dec(response(0x7558, [0x00])), isA<BleModeAckMessage>());
      expect(dec(response(0x9999, [])), isA<UnknownMessage>());
    });
  });
}
