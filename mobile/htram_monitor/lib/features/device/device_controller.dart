import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import '../../ble/htram_transport.dart';
import '../../ble/permissions.dart';
import '../../data/models.dart';
import '../../data/storage.dart';
import '../../data/time_restore.dart';
import '../../protocol/htram_protocol.dart';

enum ConnState {
  idle,
  scanning,
  connecting,
  initializing,
  connected,
  reconnecting,
  disconnecting,
  error,
}

enum DeviceError {
  bluetoothOff,
  bluetoothUnsupported,
  bluetoothUnauthorized,
  permissionDenied,
  locationServicesOff,
  scanFailed,
  connectFailed,
  incompatibleDevice,
  connectionLost,
}

enum TimeSyncState { notSent, sent, confirmed }

enum HistoryOutcome {
  running,
  complete,
  cancelled,
  timeout,
  failed,
  disconnected,
}

class HistoryProgress {
  const HistoryProgress({
    required this.outcome,
    required this.blocks,
    required this.received,
    required this.added,
    this.restored = 0,
  });

  final HistoryOutcome outcome;
  final int blocks;

  /// Записей получено от датчика.
  final int received;

  /// Новых записей сохранено (без дубликатов).
  final int added;

  /// Записей, чьи даты пересчитаны из сдвига часов датчика.
  final int restored;

  bool get isRunning => outcome == HistoryOutcome.running;
}

class ScanEntry {
  ScanEntry(this.id, this.name, this.rssi, this.seen);
  final String id;
  final String name;
  int rssi;
  DateTime seen;
}

class DiagnosticEntry {
  DiagnosticEntry(this.time, this.text);
  final DateTime time;
  final String text;
}

/// Контроллер соединения. Состояния:
/// idle → scanning → connecting → initializing → connected / error,
/// а также reconnecting и disconnecting. Все подписки, таймеры и повторы
/// отменяются при отключении.
class DeviceController extends ChangeNotifier {
  DeviceController({
    required this.storage,
    HtramTransport? transport,
    BlePermissions? permissions,
  }) : transport = transport ?? HtramTransport(),
       permissions = permissions ?? BlePermissions();

  final Storage storage;
  final HtramTransport transport;
  final BlePermissions permissions;

  static const scanTimeout = Duration(seconds: 15);
  static const historyBlockTimeout = Duration(seconds: 3);
  static const alarmSoundTimeout = Duration(seconds: 3);
  static const List<Duration> reconnectDelays = [
    Duration(seconds: 3),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];

  // ---- публичное состояние ----
  ConnState state = ConnState.idle;
  DeviceError? error;
  String? errorDetail;
  BleStatus bleStatus = BleStatus.unknown;
  PermissionState? permission;

  final Map<String, ScanEntry> _scan = {};
  List<ScanEntry> get scanResults =>
      _scan.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi));

  /// Поиск завершился (по тайм-ауту или вручную) — для «ничего не найдено».
  bool scanFinished = false;

  String? deviceId;
  String? deviceName;
  Measurement? latest;
  DateTime? lastResponseAt;
  TimeSyncState timeSync = TimeSyncState.notSent;
  int reconnectAttempt = 0;
  HistoryProgress? history;
  Duration pollInterval = const Duration(seconds: 5);

  /// Звук тревоги по последнему ответу датчика; null — состояние неизвестно.
  bool? alarmSound;

  /// Идёт чтение или запись настройки звука.
  bool alarmSoundBusy = false;

  bool rawDiagnostics = false;
  final Queue<DiagnosticEntry> _diag = Queue();
  List<DiagnosticEntry> get diagnostics => _diag.toList().reversed.toList();

  /// Данные устарели: нет ответа дольше трёх интервалов опроса.
  bool get isStale {
    final t = lastResponseAt;
    if (t == null) return true;
    final limit = pollInterval * 3 < const Duration(seconds: 15)
        ? const Duration(seconds: 15)
        : pollInterval * 3;
    return DateTime.now().difference(t) > limit;
  }

  bool get isConnected => state == ConnState.connected;

  // ---- внутреннее ----
  StreamSubscription<BleStatus>? _statusSub;
  StreamSubscription<DiscoveredDevice>? _scanSub;
  Timer? _scanTimer;
  HtramLink? _link;
  StreamSubscription<DeviceMessage>? _msgSub;
  StreamSubscription<({bool outgoing, Uint8List bytes})>? _rawSub;
  Timer? _pollTimer;
  Timer? _reconnectTimer;
  bool _userDisconnect = false;
  bool _historyCancel = false;
  Completer<HistoryBlockMessage>? _pendingBlock;
  Completer<bool>? _pendingAlarmSound;
  Completer<void>? _pendingLive;
  bool _disposed = false;

  Future<void> init() async {
    final interval = await storage.getSetting('poll_interval');
    if (interval != null) {
      pollInterval = Duration(seconds: int.tryParse(interval) ?? 5);
    }
    rawDiagnostics = await storage.getSetting('raw_diagnostics') == '1';
    permission = await permissions.check();
    _statusSub = transport.status.listen((s) {
      bleStatus = s;
      _log('ble status: ${s.name}');
      if (s != BleStatus.ready && state == ConnState.scanning) {
        stopScan();
      }
      _notify();
    });
  }

  // ---- разрешения ----

  Future<PermissionState> requestPermissions() async {
    permission = await permissions.request();
    _notify();
    return permission!;
  }

  // ---- сканирование ----

  Future<void> startScan() async {
    if (state == ConnState.scanning) return;
    error = null;
    errorDetail = null;
    if (permission != PermissionState.granted) {
      final p = await requestPermissions();
      if (p != PermissionState.granted) {
        _fail(DeviceError.permissionDenied);
        return;
      }
    }
    final bleErr = _bleStatusError();
    if (bleErr != null) {
      _fail(bleErr);
      return;
    }
    _scan.clear();
    scanFinished = false;
    state = ConnState.scanning;
    _log('scan start');
    _notify();
    final needLocation = await permissions.requiresLocationServices();
    _scanSub = transport
        .scan(requireLocationServices: needLocation)
        .listen(
          (d) {
            final e = _scan[d.id];
            if (e == null) {
              _scan[d.id] = ScanEntry(d.id, d.name, d.rssi, DateTime.now());
            } else {
              e
                ..rssi = d.rssi
                ..seen = DateTime.now();
            }
            _notify();
          },
          onError: (Object e) {
            _log('scan error: $e');
            _stopScanInternal();
            _fail(
              bleStatus == BleStatus.locationServicesDisabled
                  ? DeviceError.locationServicesOff
                  : DeviceError.scanFailed,
              '$e',
            );
          },
        );
    _scanTimer = Timer(scanTimeout, stopScan);
  }

  void stopScan() {
    if (state != ConnState.scanning) return;
    _stopScanInternal();
    scanFinished = true;
    state = ConnState.idle;
    _log('scan stop (${_scan.length} found)');
    _notify();
  }

  void _stopScanInternal() {
    _scanTimer?.cancel();
    _scanTimer = null;
    _scanSub?.cancel();
    _scanSub = null;
  }

  DeviceError? _bleStatusError() => switch (bleStatus) {
    BleStatus.poweredOff => DeviceError.bluetoothOff,
    BleStatus.unsupported => DeviceError.bluetoothUnsupported,
    BleStatus.unauthorized => DeviceError.bluetoothUnauthorized,
    BleStatus.locationServicesDisabled => DeviceError.locationServicesOff,
    _ => null,
  };

  // ---- подключение ----

  Future<bool> connect(String id, String name) async {
    _stopScanInternal();
    _reconnectTimer?.cancel();
    _userDisconnect = false;
    reconnectAttempt = 0;
    if (deviceId != id) {
      latest = null;
      lastResponseAt = null;
    }
    deviceId = id;
    deviceName = name;
    return _connectInternal();
  }

  Future<bool> _connectInternal() async {
    final id = deviceId!;
    error = null;
    errorDetail = null;
    if (state != ConnState.reconnecting) state = ConnState.connecting;
    timeSync = TimeSyncState.notSent;
    _log('connect $id');
    _notify();
    try {
      final link = await transport.connect(id);
      if (_userDisconnect || _disposed) {
        await link.close();
        return false;
      }
      _link = link;
      _msgSub = link.messages.listen(_onMessage);
      // Сырые пакеты: в журнал приложения — только по явному включению,
      // в консоль — всегда в debug-сборке (для разработки).
      if (rawDiagnostics || kDebugMode) {
        _rawSub = link.raw.listen((r) {
          final line = '${r.outgoing ? '>>' : '<<'} ${_hex(r.bytes)}';
          if (rawDiagnostics) {
            _log(line);
          } else {
            debugPrint('HTRAM $line');
          }
        });
      }
      unawaited(link.disconnected.then((reason) => _onLinkLost(link, reason)));

      state = ConnState.initializing;
      _notify();
      await link.send(Commands.changeBleMode());
      _log('cmd 7458 sent');
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!link.isOpen) return false;
      await link.send(Commands.timeSync(DateTime.now()));
      timeSync = TimeSyncState.sent;
      _log('cmd 2242 sent');

      await storage.upsertDevice(id, deviceName ?? id);
      state = ConnState.connected;
      reconnectAttempt = 0;
      _notify();
      _startPolling();
      unawaited(_afterConnect(link));
      return true;
    } on IncompatibleDeviceException catch (e) {
      _log('incompatible: ${e.detail}');
      await _teardownLink();
      _fail(DeviceError.incompatibleDevice, e.detail);
      return false;
    } catch (e) {
      _log('connect failed: $e');
      await _teardownLink();
      if (state == ConnState.reconnecting && !_userDisconnect) {
        _scheduleReconnect();
      } else {
        _fail(DeviceError.connectFailed, '$e');
      }
      return false;
    }
  }

  void _onLinkLost(HtramLink link, Object? reason) {
    if (!identical(link, _link)) return;
    _log('link lost: ${reason ?? '-'}');
    _teardownLink();
    if (_userDisconnect || _disposed) return;
    _finishHistory(HistoryOutcome.disconnected);
    reconnectAttempt = 0;
    state = ConnState.reconnecting;
    error = DeviceError.connectionLost;
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (reconnectAttempt >= reconnectDelays.length) {
      _fail(DeviceError.connectionLost);
      return;
    }
    final delay = reconnectDelays[reconnectAttempt++];
    state = ConnState.reconnecting;
    _log('reconnect #$reconnectAttempt in ${delay.inSeconds}s');
    _notify();
    _reconnectTimer = Timer(delay, () {
      if (_userDisconnect || _disposed) return;
      _connectInternal();
    });
  }

  /// Ручное отключение: прекращает и авто-переподключение.
  Future<void> disconnect() async {
    _userDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (state == ConnState.idle) return;
    _historyCancel = true;
    _finishHistory(HistoryOutcome.cancelled);
    state = ConnState.disconnecting;
    _notify();
    await _teardownLink();
    state = ConnState.idle;
    error = null;
    _log('disconnected by user');
    _notify();
  }

  Future<void> _teardownLink() async {
    // До первого await: ожидающая операция должна прерваться сразу.
    alarmSound = null;
    final p = _pendingAlarmSound;
    _pendingAlarmSound = null;
    if (p != null && !p.isCompleted) {
      p.completeError(StateError('disconnected'));
    }
    _pollTimer?.cancel();
    _pollTimer = null;
    await _msgSub?.cancel();
    _msgSub = null;
    await _rawSub?.cancel();
    _rawSub = null;
    final l = _link;
    _link = null;
    await l?.close();
  }

  void _fail(DeviceError e, [String? detail]) {
    error = e;
    errorDetail = detail;
    state = ConnState.error;
    _log('error: ${e.name} ${detail ?? ''}');
    _notify();
  }

  // ---- опрос ----

  Future<void> setPollInterval(Duration d) async {
    pollInterval = d;
    await storage.setSetting('poll_interval', '${d.inSeconds}');
    if (isConnected && !(history?.isRunning ?? false)) _startPolling();
    _notify();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _poll();
    _pollTimer = Timer.periodic(pollInterval, (_) => _poll());
  }

  Future<void> _poll() async {
    final l = _link;
    if (l == null || (history?.isRunning ?? false)) return;
    try {
      await l.send(Commands.realtime());
    } catch (e) {
      _log('poll write failed: $e');
    }
    _notify(); // обновить признак устаревания
  }

  void _onMessage(DeviceMessage m) {
    switch (m) {
      case RealtimeMessage():
        final now = DateTime.now();
        lastResponseAt = now;
        final p = _pendingLive;
        _pendingLive = null;
        if (p != null && !p.isCompleted) p.complete();
        final measured = Measurement(
          deviceId: deviceId!,
          timeUtc: now.toUtc(),
          source: MeasurementSource.live,
          co2: m.co2,
          temperature: m.temperature,
          humidity: m.humidity,
          battery: m.battery,
          charging: m.charging,
        );
        if (measured.isPlausible) {
          latest = measured;
          storage.insertLive(measured);
        } else {
          _log('sensor is warming up, reading skipped');
        }
        _notify();
      case BleModeAckMessage():
        _log('ble mode ack');
      case TimeSyncAckMessage():
        timeSync = TimeSyncState.confirmed;
        _log('time sync confirmed');
        _notify();
      case HistoryBlockMessage():
        final p = _pendingBlock;
        _pendingBlock = null;
        if (p != null && !p.isCompleted) p.complete(m);
      case AlarmSoundMessage(:final enabled):
        _log('alarm sound: ${enabled ? 'on' : 'off'}');
        alarmSound = enabled;
        final p = _pendingAlarmSound;
        _pendingAlarmSound = null;
        if (p != null && !p.isCompleted) p.complete(enabled);
        _notify();
      case AlarmSoundSetAckMessage():
        _log('alarm sound set ack');
      case MalformedMessage(:final frame, :final reason):
        _log('malformed ${frame.command.toRadixString(16)}: $reason');
      case UnknownMessage(:final frame):
        _log('unknown response ${frame.command.toRadixString(16)}');
    }
  }

  // ---- звук тревоги ----

  /// Настройку звука можно читать и менять: есть связь, нет другой операции.
  bool get canChangeAlarmSound =>
      isConnected && !alarmSoundBusy && !(history?.isRunning ?? false);

  /// Читает состояние звука. Возвращает false, если датчик не ответил.
  Future<bool> refreshAlarmSound() => _alarmSoundOperation((link) async {
    await _readAlarmSound(link);
    return true;
  });

  /// Меняет звук и перечитывает состояние. Возвращает true, только если
  /// датчик подтвердил новое значение.
  Future<bool> setAlarmSound(bool enabled) =>
      _alarmSoundOperation((link) async {
        await link.send(Commands.alarmSoundSet(enabled));
        _log('cmd 2643 sent: ${enabled ? 'on' : 'off'}');
        return await _readAlarmSound(link) == enabled;
      });

  Future<bool> _alarmSoundOperation(
    Future<bool> Function(HtramLink link) body,
  ) async {
    final link = _link;
    if (link == null || !canChangeAlarmSound) return false;
    alarmSoundBusy = true;
    _notify();
    try {
      return await body(link);
    } catch (e) {
      _log('alarm sound failed: $e');
      // Прежнее значение после неподтверждённой записи недостоверно.
      if (identical(_link, link)) alarmSound = null;
      return false;
    } finally {
      alarmSoundBusy = false;
      _notify();
    }
  }

  /// Запрашивает состояние; при молчании повторяет запрос один раз.
  Future<bool> _readAlarmSound(HtramLink link) async {
    for (var attempt = 0; ; attempt++) {
      final c = Completer<bool>();
      _pendingAlarmSound = c;
      // Связь может оборваться ещё во время send, до ожидания ответа.
      c.future.ignore();
      await link.send(Commands.alarmSoundGet());
      try {
        return await c.future.timeout(alarmSoundTimeout);
      } on TimeoutException {
        if (attempt >= 1 || !link.isOpen) rethrow;
        _log('alarm sound: retry');
      }
    }
  }

  // ---- история ----

  /// Настройка звука, затем — если память датчика уже загружали — записи,
  /// появившиеся с прошлого раза. Первая, долгая загрузка — только вручную.
  Future<void> _afterConnect(HtramLink link) async {
    await refreshAlarmSound();
    if (!identical(_link, link) || !isConnected) return;
    if (await storage.getSetting(_historyPositionKey) == null) return;
    if (identical(_link, link)) await downloadHistory();
  }

  String get _historyPositionKey => '${Storage.historyPositionKey}$deviceId';

  /// Читает память датчика — кольцо блоков по 16 записей. Конец данных —
  /// пустой блок. Молчание датчика — ошибка, а не конец.
  Future<void> downloadHistory() async {
    final link = _link;
    if (link == null || !isConnected || (history?.isRunning ?? false)) return;
    _historyCancel = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    var blocks = 0, received = 0, added = 0, restored = 0;
    final allDeviceTs = <int>[]; // в порядке адресов журнала
    void progress(HistoryOutcome o) {
      history = HistoryProgress(
        outcome: o,
        blocks: blocks,
        received: received,
        added: added,
        restored: restored,
      );
      _notify();
    }

    progress(HistoryOutcome.running);
    _log('history start');
    var address = List<int>.of(historyStartAddress);
    // Продолжение с последнего прочитанного блока: «адрес:первая метка».
    final positionKey = _historyPositionKey;
    int? resumeTs;
    var lastPoll = DateTime.now();
    final seen = <String>{};
    var outcome = HistoryOutcome.failed;
    try {
      final saved = (await storage.getSetting(positionKey))?.split(':');
      if (saved != null && saved.length == 2) {
        final a = int.parse(saved[0]);
        address = [a >> 24 & 0xFF, a >> 16 & 0xFF, a >> 8 & 0xFF, a & 0xFF];
        resumeTs = int.parse(saved[1]);
      }
      while (true) {
        if (_historyCancel) {
          outcome = HistoryOutcome.cancelled;
          break;
        }
        if (!link.isOpen) {
          outcome = HistoryOutcome.disconnected;
          break;
        }
        final HistoryBlockMessage block;
        try {
          block = await _requestBlock(link, address);
        } on TimeoutException {
          if (_historyCancel) {
            outcome = HistoryOutcome.cancelled;
          } else if (!link.isOpen) {
            outcome = HistoryOutcome.disconnected;
          } else {
            outcome = HistoryOutcome.timeout;
          }
          break;
        }
        if (_historyCancel) {
          outcome = HistoryOutcome.cancelled;
          break;
        }
        if (resumeTs != null) {
          final same = block.records.firstOrNull?.timestamp == resumeTs;
          resumeTs = null;
          if (!same) {
            _log('history: memory changed, reading from the start');
            address = List<int>.of(historyStartAddress);
            continue;
          }
        }
        final isPointer = listEquals(address, historyStartAddress);
        if (block.records.isEmpty && (!isPointer || block.isLast)) {
          outcome = HistoryOutcome.complete;
          break;
        }
        blocks++;
        received += block.records.length;
        allDeviceTs.addAll(block.records.map((r) => r.timestamp));
        added += await storage.insertHistory([
          for (final r in block.records)
            Measurement(
              deviceId: deviceId!,
              timeUtc: r.timeUtc,
              source: MeasurementSource.history,
              co2: r.co2,
              temperature: r.temperature,
              humidity: r.humidity,
              deviceTs: r.timestamp,
            ),
        ]);
        // Запоминаем место только на записях с верными часами: датам до
        // синхронизации нужен следующий за ними скачок времени.
        if (block.records.isNotEmpty &&
            block.records.last.timestamp >= unsyncedBefore) {
          final a = address.fold(0, (v, b) => v << 8 | b);
          await storage.setSetting(
            positionKey,
            '$a:${block.records.first.timestamp}',
          );
        }
        if (blocks == 1 || blocks % 10 == 0) progress(HistoryOutcome.running);
        final key = _hex(Uint8List.fromList(block.nextAddress));
        if (block.isLast || !seen.add(key)) {
          // Кольцо прочитано целиком.
          outcome = HistoryOutcome.complete;
          break;
        }
        address = block.nextAddress;
        // Показания на экране не должны замирать на время загрузки.
        if (DateTime.now().difference(lastPoll) >= pollInterval) {
          lastPoll = DateTime.now();
          final live = Completer<void>();
          _pendingLive = live;
          await link.send(Commands.realtime());
          await live.future.timeout(
            const Duration(seconds: 1),
            onTimeout: () {},
          );
        }
      }
    } catch (e) {
      _log('history error: $e');
      outcome = link.isOpen
          ? HistoryOutcome.failed
          : HistoryOutcome.disconnected;
    }
    _pendingBlock = null;
    // Даты записей до синхронизации — по скачку часов в журнале.
    final fixed = restoreTimes(allDeviceTs);
    final map = <int, DateTime>{
      for (var i = 0; i < fixed.length; i++)
        if (fixed[i] != null)
          allDeviceTs[i]: DateTime.fromMillisecondsSinceEpoch(
            fixed[i]! * 1000,
            isUtc: true,
          ),
    };
    restored = map.length;
    if (map.isNotEmpty) {
      await storage.applyRestoredTimes(deviceId!, map);
    }
    _log(
      'history ${outcome.name}: blocks=$blocks received=$received '
      'added=$added restored=$restored crcErrors=${link.assembler.crcErrors} '
      'dropped=${link.assembler.droppedBytes}',
    );
    if (history?.isRunning ?? false) {
      progress(outcome);
    } else if (history != null) {
      final h = history!;
      history = HistoryProgress(
        outcome: h.outcome,
        blocks: h.blocks,
        received: h.received,
        added: h.added,
        restored: restored,
      );
      _notify();
    }
    if (isConnected && identical(_link, link)) _startPolling();
  }

  /// Запрашивает блок; при молчании повторяет запрос один раз, чтобы
  /// потерянный ответ не был принят за конец данных.
  Future<HistoryBlockMessage> _requestBlock(
    HtramLink link,
    List<int> address,
  ) async {
    for (var attempt = 0; ; attempt++) {
      final c = Completer<HistoryBlockMessage>();
      _pendingBlock = c;
      await link.send(Commands.historyBlock(address));
      try {
        return await c.future.timeout(historyBlockTimeout);
      } on TimeoutException {
        if (attempt >= 1 || _historyCancel || !link.isOpen) rethrow;
        _log('history: retry ${_hex(Uint8List.fromList(address))}');
      }
    }
  }

  void cancelHistory() {
    _historyCancel = true;
    final p = _pendingBlock;
    if (p != null && !p.isCompleted) {
      p.completeError(TimeoutException('cancelled'));
    }
  }

  void _finishHistory(HistoryOutcome o) {
    final h = history;
    if (h != null && h.isRunning) {
      history = HistoryProgress(
        outcome: o,
        blocks: h.blocks,
        received: h.received,
        added: h.added,
      );
    }
  }

  // ---- диагностика ----

  Future<void> setRawDiagnostics(bool v) async {
    rawDiagnostics = v;
    await storage.setSetting('raw_diagnostics', v ? '1' : '0');
    _notify();
  }

  void clearDiagnostics() {
    _diag.clear();
    _notify();
  }

  void _log(String s) {
    _diag.add(DiagnosticEntry(DateTime.now(), '[${state.name}] $s'));
    while (_diag.length > 300) {
      _diag.removeFirst();
    }
    if (kDebugMode) debugPrint('HTRAM $s');
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ');

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _userDisconnect = true;
    _statusSub?.cancel();
    _stopScanInternal();
    _reconnectTimer?.cancel();
    _teardownLink();
    super.dispose();
  }
}
