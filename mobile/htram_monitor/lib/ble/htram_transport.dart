import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import '../protocol/htram_protocol.dart';

class IncompatibleDeviceException implements Exception {
  IncompatibleDeviceException(this.detail);
  final String detail;
  @override
  String toString() => 'IncompatibleDevice: $detail';
}

class ConnectFailedException implements Exception {
  ConnectFailedException(this.detail);
  final String detail;
  @override
  String toString() => 'ConnectFailed: $detail';
}

/// BLE-транспорт: сканирование и подключение. Байты протокола не разбирает —
/// только собирает кадры и отдаёт их [DeviceMessage.decode].
class HtramTransport {
  HtramTransport([FlutterReactiveBle? ble]) : ble = ble ?? FlutterReactiveBle();

  final FlutterReactiveBle ble;

  Stream<BleStatus> get status => ble.statusStream;
  BleStatus get statusNow => ble.status;

  /// Ищет устройства по префиксу имени. Custom service в рекламе не требуется
  /// (SPEC: не проверено на реальном устройстве).
  Stream<DiscoveredDevice> scan({required bool requireLocationServices}) => ble
      .scanForDevices(
        withServices: const [],
        scanMode: ScanMode.lowLatency,
        requireLocationServicesEnabled: requireLocationServices,
      )
      .where((d) => d.name.toUpperCase().startsWith(HtramGatt.namePrefix));

  Future<HtramLink> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final link = HtramLink._(ble, deviceId);
    await link._open(timeout);
    return link;
  }
}

/// Активное соединение с датчиком.
class HtramLink {
  HtramLink._(this._ble, this.deviceId);

  final FlutterReactiveBle _ble;
  final String deviceId;
  final FrameAssembler assembler = FrameAssembler();

  StreamSubscription<ConnectionStateUpdate>? _connSub;
  StreamSubscription<List<int>>? _notifySub;
  Characteristic? _write;
  bool _writeWithResponse = true;
  Future<void> _queue = Future.value();
  bool _closed = false;

  final _messages = StreamController<DeviceMessage>.broadcast();
  final _raw = StreamController<({bool outgoing, Uint8List bytes})>.broadcast();
  final _disconnected = Completer<Object?>();

  Stream<DeviceMessage> get messages => _messages.stream;

  /// Сырые пакеты — только для диагностики по явному включению.
  Stream<({bool outgoing, Uint8List bytes})> get raw => _raw.stream;

  /// Завершается при разрыве соединения (с ошибкой или без).
  Future<Object?> get disconnected => _disconnected.future;
  bool get isOpen => !_closed && !_disconnected.isCompleted;

  Future<void> _open(Duration timeout) async {
    final connected = Completer<void>();
    _connSub = _ble
        .connectToDevice(id: deviceId, connectionTimeout: timeout)
        .listen(
          (u) {
            switch (u.connectionState) {
              case DeviceConnectionState.connected:
                if (!connected.isCompleted) connected.complete();
              case DeviceConnectionState.disconnected:
                final err = u.failure?.message;
                if (!connected.isCompleted) {
                  connected.completeError(
                    ConnectFailedException(err ?? 'disconnected'),
                  );
                }
                _markDisconnected(err);
              case DeviceConnectionState.connecting:
              case DeviceConnectionState.disconnecting:
                break;
            }
          },
          onError: (Object e) {
            if (!connected.isCompleted) {
              connected.completeError(ConnectFailedException('$e'));
            }
            _markDisconnected(e);
          },
        );

    try {
      await connected.future.timeout(timeout + const Duration(seconds: 5));
    } on TimeoutException {
      await close();
      throw ConnectFailedException('timeout');
    } catch (_) {
      await close();
      rethrow;
    }

    try {
      if (Platform.isAndroid) {
        try {
          await _ble.requestMtu(deviceId: deviceId, mtu: 247);
        } catch (_) {
          // Пакеты протокола помещаются в MTU по умолчанию.
        }
      }
      await _ble.discoverAllServices(deviceId);
      final services = await _ble.getDiscoveredServices(deviceId);
      final serviceId = Uuid.parse(HtramGatt.service);
      final svc = services.where((s) => s.id == serviceId).firstOrNull;
      if (svc == null) {
        throw IncompatibleDeviceException('service not found');
      }
      Characteristic? find(String id) {
        final u = Uuid.parse(id);
        return svc.characteristics.where((c) => c.id == u).firstOrNull;
      }

      final w = find(HtramGatt.write);
      final n = find(HtramGatt.notify);
      if (w == null || n == null) {
        throw IncompatibleDeviceException('characteristics not found');
      }
      if (!w.isWritableWithResponse && !w.isWritableWithoutResponse) {
        throw IncompatibleDeviceException('write characteristic not writable');
      }
      if (!n.isNotifiable && !n.isIndicatable) {
        throw IncompatibleDeviceException(
          'notify characteristic not notifiable',
        );
      }
      _write = w;
      _writeWithResponse = w.isWritableWithResponse;
      _notifySub = n.subscribe().listen((chunk) {
        _raw.add((outgoing: false, bytes: Uint8List.fromList(chunk)));
        for (final f in assembler.add(chunk)) {
          _messages.add(DeviceMessage.decode(f));
        }
      }, onError: (Object e) => _markDisconnected(e));
    } catch (_) {
      await close();
      rethrow;
    }
  }

  /// Последовательная запись: команды никогда не пишутся параллельно.
  Future<void> send(Uint8List packet) {
    final w = _write;
    if (w == null || !isOpen) {
      return Future.error(StateError('not connected'));
    }
    final f = _queue.then((_) async {
      _raw.add((outgoing: true, bytes: packet));
      await w.write(packet, withResponse: _writeWithResponse);
    });
    _queue = f.catchError((_) {});
    return f;
  }

  void _markDisconnected(Object? reason) {
    if (!_disconnected.isCompleted) _disconnected.complete(reason);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _notifySub?.cancel();
    await _connSub?.cancel(); // отмена подписки разрывает соединение
    _markDisconnected(null);
    await _messages.close();
    await _raw.close();
  }
}
