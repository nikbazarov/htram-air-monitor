import 'dart:typed_data';

import 'frame.dart';

/// Коды команд (телефон → датчик) и ответов (датчик → телефон).
abstract final class Cmd {
  static const int changeBleMode = 0x7458;
  static const int timeSync = 0x2242;
  static const int realtime = 0x4044;
  static const int history = 0x2093;

  /// Звук тревоги (пищалка): чтение и запись.
  static const int alarmSoundGet = 0x2623;
  static const int alarmSoundSet = 0x2643;

  /// Ответ = код команды + 0x0100 (наблюдалось на реальном датчике).
  static const int changeBleModeAck = 0x7558;
  static const int timeSyncAck = 0x2342;
  static const int realtimeResponse = 0x4144;
  static const int historyResponse = 0x2193;
  static const int alarmSoundResponse = 0x2723;
  static const int alarmSoundSetAck = 0x2743;
}

/// Адрес, с которого начинается чтение истории, и признак последнего блока.
const List<int> historyStartAddress = [0xFF, 0xFF, 0xFF, 0xFF];

abstract final class Commands {
  static Uint8List changeBleMode() => Frame(
    command: Cmd.changeBleMode,
    body: const [0x01, 0x01, 0x00],
  ).encode();

  static Uint8List realtime() =>
      Frame(command: Cmd.realtime, body: const [0x02, 0x00]).encode();

  /// Установка часов датчика. Тело как в web/app.js: `01 YY MM DD hh mm ss`
  /// (UTC). Python-версия пропускала ведущий `01`.
  static Uint8List timeSync(DateTime now) {
    final u = now.toUtc();
    return Frame(
      command: Cmd.timeSync,
      body: [0x01, u.year % 100, u.month, u.day, u.hour, u.minute, u.second],
    ).encode();
  }

  /// Запрос состояния звука тревоги.
  static Uint8List alarmSoundGet() =>
      Frame(command: Cmd.alarmSoundGet, body: const [0x01, 0x00]).encode();

  /// Включает или выключает звук тревоги. Датчик хранит настройку сам.
  static Uint8List alarmSoundSet(bool enabled) => Frame(
    command: Cmd.alarmSoundSet,
    body: [0x01, 0x00, 0x00, enabled ? 0x01 : 0x00],
  ).encode();

  static Uint8List historyBlock(List<int> address) {
    if (address.length != 4) {
      throw ArgumentError.value(address, 'address', 'must be 4 bytes');
    }
    return Frame(command: Cmd.history, body: [0x01, ...address]).encode();
  }
}

int _int8(int b) => b >= 0x80 ? b - 0x100 : b;

sealed class DeviceMessage {
  const DeviceMessage();

  /// Разбирает проверенный кадр. Возвращает [UnknownMessage] для неизвестных
  /// кодов и [MalformedMessage] для известных кодов с неверной длиной.
  static DeviceMessage decode(Frame f) {
    final b = f.body;
    switch (f.command) {
      case Cmd.realtimeResponse:
        // b[0] — служебный байт (статус?), далее данные.
        if (b.length < 7) return MalformedMessage(f, 'realtime body < 7');
        return RealtimeMessage(
          co2: (b[1] << 8) | b[2],
          temperature: _int8(b[3]),
          humidity: b[4],
          battery: b[5],
          charging: b[6] == 1,
        );
      case Cmd.historyResponse:
        if (b.length < 5) return MalformedMessage(f, 'history body < 5');
        final next = b.sublist(1, 5);
        final payload = b.sublist(5);
        final records = <HistoryRecordRaw>[];
        var skipped = 0;
        for (var i = 0; i + 8 <= payload.length; i += 8) {
          final bd = ByteData.sublistView(payload, i, i + 8);
          final ts = bd.getUint32(0);
          // Пустые ячейки флеш-памяти (0xFF…) и нулевые метки не являются
          // измерениями.
          if (ts == 0xFFFFFFFF || ts == 0) {
            skipped++;
            continue;
          }
          records.add(
            HistoryRecordRaw(
              timestamp: ts,
              co2: bd.getUint16(4),
              temperature: bd.getInt8(6),
              humidity: bd.getUint8(7),
            ),
          );
        }
        return HistoryBlockMessage(
          nextAddress: next,
          records: records,
          skippedRecords: skipped,
          trailingBytes: payload.length % 8,
        );
      case Cmd.alarmSoundResponse:
        // Тело: 01 00 00 SS, SS = 1 — звук включён, 0 — выключен.
        if (b.length < 4) return MalformedMessage(f, 'alarm sound body < 4');
        if (b[3] > 1) return MalformedMessage(f, 'alarm sound value ${b[3]}');
        return AlarmSoundMessage(enabled: b[3] == 1);
      case Cmd.alarmSoundSetAck:
        return const AlarmSoundSetAckMessage();
      case Cmd.timeSyncAck:
        return const TimeSyncAckMessage();
      case Cmd.changeBleModeAck:
        return const BleModeAckMessage();
      default:
        return UnknownMessage(f);
    }
  }
}

class RealtimeMessage extends DeviceMessage {
  const RealtimeMessage({
    required this.co2,
    required this.temperature,
    required this.humidity,
    required this.battery,
    required this.charging,
  });

  final int co2;
  final int temperature;
  final int humidity;

  /// 0 (пусто) … 4 (полная).
  final int battery;
  final bool charging;
}

class HistoryRecordRaw {
  const HistoryRecordRaw({
    required this.timestamp,
    required this.co2,
    required this.temperature,
    required this.humidity,
  });

  /// Unix-время, секунды, UTC.
  final int timestamp;
  final int co2;
  final int temperature;
  final int humidity;

  DateTime get timeUtc =>
      DateTime.fromMillisecondsSinceEpoch(timestamp * 1000, isUtc: true);
}

class HistoryBlockMessage extends DeviceMessage {
  const HistoryBlockMessage({
    required this.nextAddress,
    required this.records,
    required this.skippedRecords,
    required this.trailingBytes,
  });

  final List<int> nextAddress;
  final List<HistoryRecordRaw> records;
  final int skippedRecords;
  final int trailingBytes;

  /// Последний блок: следующий адрес `FF FF FF FF`. Записи этого блока
  /// тоже учитываются (Python-версия их отбрасывала).
  bool get isLast => nextAddress.every((b) => b == 0xFF);
}

class BleModeAckMessage extends DeviceMessage {
  const BleModeAckMessage();
}

class TimeSyncAckMessage extends DeviceMessage {
  const TimeSyncAckMessage();
}

class AlarmSoundMessage extends DeviceMessage {
  const AlarmSoundMessage({required this.enabled});
  final bool enabled;
}

class AlarmSoundSetAckMessage extends DeviceMessage {
  const AlarmSoundSetAckMessage();
}

class UnknownMessage extends DeviceMessage {
  const UnknownMessage(this.frame);
  final Frame frame;
}

class MalformedMessage extends DeviceMessage {
  const MalformedMessage(this.frame, this.reason);
  final Frame frame;
  final String reason;
}
