import 'dart:async';
import 'dart:typed_data';

import 'package:htram_monitor/ble/htram_transport.dart';
import 'package:htram_monitor/data/models.dart';
import 'package:htram_monitor/data/storage.dart';
import 'package:htram_monitor/protocol/htram_protocol.dart';

/// Имитация датчика: звук тревоги и память истории.
class FakeLink implements HtramLink {
  bool sound = true;
  bool answers = true;
  bool acceptsWrites = true;
  @override
  final FrameAssembler assembler = FrameAssembler();
  final List<int> commands = [];

  /// Кольцо памяти: метки времени записей по блокам; остальное стёрто.
  List<List<int>> blocks = [];
  static const ringStart = 0x200000;

  /// Адрес, на который датчик не отвечает.
  int? silentAt;
  final List<int> reads = [];
  // late: создаются внутри зоны fakeAsync, иначе её часы на них не действуют.
  late final _messages = StreamController<DeviceMessage>.broadcast();
  late final _disconnected = Completer<Object?>();

  @override
  Stream<DeviceMessage> get messages => _messages.stream;
  @override
  Stream<({bool outgoing, Uint8List bytes})> get raw => const Stream.empty();
  @override
  Future<Object?> get disconnected => _disconnected.future;
  @override
  bool get isOpen => !_disconnected.isCompleted;

  void drop() => _disconnected.complete('lost');

  @override
  Future<void> send(Uint8List packet) async {
    final f = FrameAssembler().add(packet).single;
    commands.add(f.command);
    if (f.command == Cmd.alarmSoundSet && acceptsWrites) {
      sound = f.body[3] == 1;
    }
    if (f.command == Cmd.alarmSoundGet && answers) {
      _messages.add(AlarmSoundMessage(enabled: sound));
    }
    if (f.command == Cmd.history) {
      final a = ByteData.sublistView(f.body, 1).getUint32(0);
      reads.add(a);
      if (a == silentAt) return;
      final i = (a - ringStart) ~/ 0x80;
      final has = a != 0xFFFFFFFF && i < blocks.length;
      final next = has ? a + 0x80 : ringStart;
      _messages.add(
        HistoryBlockMessage(
          nextAddress: [
            next >> 24,
            next >> 16 & 255,
            next >> 8 & 255,
            next & 255,
          ],
          records: [
            if (has)
              for (final ts in blocks[i])
                HistoryRecordRaw(
                  timestamp: ts,
                  co2: 600,
                  temperature: 20,
                  humidity: 45,
                ),
          ],
          skippedRecords: 0,
          trailingBytes: 0,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    if (isOpen) _disconnected.complete(null);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeTransport implements HtramTransport {
  FakeTransport(this.link);
  final FakeLink link;
  @override
  Future<HtramLink> connect(String deviceId, {Duration? timeout}) async => link;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeStorage implements Storage {
  final Map<String, String?> settings = {};
  final Set<int> history = {};
  List<SeriesPoint> points = const [];
  List<Measurement> data = const [];

  @override
  Future<String?> getSetting(String key) async => settings[key];
  @override
  Future<void> setSetting(String key, String? value) async =>
      settings[key] = value;
  @override
  Future<int> insertHistory(List<Measurement> list) async =>
      list.where((m) => history.add(m.deviceTs!)).length;
  @override
  Future<int> applyRestoredTimes(String id, Map<int, DateTime> m) async =>
      m.length;
  @override
  Future<List<SeriesPoint>> series({
    required String deviceId,
    required DateTime fromUtc,
    required Duration bucket,
  }) async => points;
  @override
  Future<List<Measurement>> measurements({
    String? deviceId,
    DateTime? fromUtc,
    DateTime? toUtc,
    MeasurementSource? source,
  }) async => [
    for (final m in data)
      if (fromUtc == null || m.timeUtc.isAfter(fromUtc)) m,
  ];
  @override
  Future<void> upsertDevice(String id, String name) async {}
  @override
  Future<List<SavedDevice>> devices() async => const [
    SavedDevice(id: 'id', name: 'HTRAM-1'),
  ];
  @override
  Future<({int live, int history})> counts() async => (live: 0, history: 0);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
