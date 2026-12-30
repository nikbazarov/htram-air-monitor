import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htram_monitor/app.dart';
import 'package:htram_monitor/ble/htram_transport.dart';
import 'package:htram_monitor/ble/permissions.dart';
import 'package:htram_monitor/data/models.dart';
import 'package:htram_monitor/data/storage.dart';
import 'package:htram_monitor/features/device/device_controller.dart';
import 'package:htram_monitor/protocol/htram_protocol.dart';
import 'package:material_ui/material_ui.dart';

/// Имитация датчика: отвечает только на команды звука.
class FakeLink implements HtramLink {
  bool sound = true;
  bool answers = true;
  bool acceptsWrites = true;
  final List<int> commands = [];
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

void main() {
  void run(
    FakeLink link,
    void Function(FakeAsync async, DeviceController c) body,
  ) => fakeAsync((async) {
    final c = DeviceController(
      storage: FakeStorage(),
      transport: FakeTransport(link),
      permissions: BlePermissions(),
    );
    c.connect('id', 'HTRAM');
    async.elapse(const Duration(seconds: 2));
    expect(c.isConnected, isTrue);
    body(async, c);
    c.dispose();
    async.flushMicrotasks();
  });

  bool? set(FakeAsync async, DeviceController c, bool v) {
    bool? result;
    c.setAlarmSound(v).then((r) => result = r);
    async.elapse(const Duration(seconds: 10));
    return result;
  }

  test('состояние читается при подключении', () {
    run(FakeLink()..sound = false, (async, c) {
      expect(c.alarmSound, isFalse);
      expect(c.alarmSoundBusy, isFalse);
    });
  });

  test('запись подтверждается повторным чтением', () {
    final link = FakeLink();
    run(link, (async, c) {
      expect(set(async, c, false), isTrue);
      expect(link.sound, isFalse);
      expect(c.alarmSound, isFalse);
      expect(set(async, c, true), isTrue);
      expect(c.alarmSound, isTrue);
    });
  });

  test('датчик проигнорировал запись: показываем его значение', () {
    run(FakeLink()..acceptsWrites = false, (async, c) {
      expect(set(async, c, false), isFalse);
      expect(c.alarmSound, isTrue);
    });
  });

  test('нет ответа: один повтор, состояние неизвестно', () {
    final link = FakeLink();
    run(link, (async, c) {
      link
        ..answers = false
        ..commands.clear();
      expect(set(async, c, false), isFalse);
      expect(link.commands.where((x) => x == Cmd.alarmSoundGet), hasLength(2));
      expect(c.alarmSound, isNull);
      expect(c.alarmSoundBusy, isFalse);
    });
  });

  test('обрыв связи во время записи', () {
    final link = FakeLink();
    run(link, (async, c) {
      link.answers = false;
      bool? result;
      c.setAlarmSound(false).then((r) => result = r);
      async.elapse(const Duration(milliseconds: 100));
      link.drop();
      async.flushMicrotasks();
      expect(result, isFalse);
      expect(c.alarmSound, isNull);
      expect(c.alarmSoundBusy, isFalse);
    });
  });

  testWidgets('путь пользователя: переключатель на мониторе и в настройках', (
    tester,
  ) async {
    final link = FakeLink();
    final storage = FakeStorage();
    final c = DeviceController(
      storage: storage,
      transport: FakeTransport(link),
      permissions: BlePermissions(),
    );
    await tester.pumpWidget(
      HtramApp(
        storage: storage,
        settings: AppSettings(storage)..locale = const Locale('ru'),
        device: c,
      ),
    );
    await tester.pump();
    // На экране монитора есть секундный таймер: pumpAndSettle не годится.
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.tap(find.text('Подключить'));
    await settle();
    expect(c.isConnected, isTrue);

    final tile = find.widgetWithText(SwitchListTile, 'Звук тревоги');
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await settle();
    expect(link.sound, isFalse);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await settle();
    expect(c.isConnected, isTrue, reason: 'настройки не рвут связь');

    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    await tester.tap(tile);
    await settle();
    expect(link.sound, isTrue);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);

    // Назад на монитор — связь на месте; уход с монитора — отключение.
    await tester.tap(find.byType(BackButton));
    await settle();
    expect(c.isConnected, isTrue);
    await tester.tap(find.byType(BackButton));
    await settle();
    expect(c.isConnected, isFalse);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
