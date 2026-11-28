import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/storage.dart';
import '../features/device/device_controller.dart';

/// macOS: передаёт последние показания в строку меню и виджет WidgetKit
/// (нативная часть — `macos/Runner/AppDelegate.swift`, канал `htram/desktop`).
class DesktopBridge {
  DesktopBridge({
    required this.device,
    required this.settings,
    required this.storage,
  });

  final DeviceController device;
  final AppSettings settings;
  final Storage storage;

  static const _channel = MethodChannel('htram/desktop');
  static const sparkHours = 3;
  static const sparkBuckets = 36;

  static bool get isSupported => !kIsWeb && Platform.isMacOS;

  DateTime? _sentResponseAt;
  bool? _sentConnected;
  String? _sentLang;
  List<int>? _spark;
  DateTime _sparkAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;

  void start() {
    if (!isSupported) return;
    device.addListener(_onChange);
    settings.addListener(_onChange);
    _onChange();
  }

  void dispose() {
    device.removeListener(_onChange);
    settings.removeListener(_onChange);
  }

  String get _lang {
    final l =
        settings.locale?.languageCode ??
        PlatformDispatcher.instance.locale.languageCode;
    return l == 'ru' ? 'ru' : 'en';
  }

  Future<void> _onChange() async {
    final m = device.latest;
    final connected = device.isConnected && !device.isStale;
    // Отправляем только при новом ответе датчика, смене связи или языка.
    if (m == null ||
        (device.lastResponseAt == _sentResponseAt &&
            connected == _sentConnected &&
            _lang == _sentLang)) {
      return;
    }
    if (_busy) return;
    _busy = true;
    try {
      _sentResponseAt = device.lastResponseAt;
      _sentConnected = connected;
      _sentLang = _lang;
      if (DateTime.now().difference(_sparkAt) > const Duration(minutes: 1)) {
        _spark = await _buildSpark(m.deviceId);
        _sparkAt = DateTime.now();
      }
      await _channel.invokeMethod<void>('update', {
        'co2': m.co2,
        'temp': m.temperature,
        'hum': m.humidity,
        'battery': m.battery,
        'charging': m.charging,
        'ts':
            (device.lastResponseAt ?? m.timeUtc).millisecondsSinceEpoch /
            1000.0,
        'device': device.deviceName,
        'connected': connected,
        'lang': _lang,
        'spark': _spark,
        'sparkHours': sparkHours,
      });
    } on MissingPluginException {
      // Нативная часть не подключена (например, в тестах).
    } catch (e) {
      debugPrint('DesktopBridge: $e');
    } finally {
      _busy = false;
    }
  }

  /// Средний CO₂ по равным интервалам за последние [sparkHours] ч; -1 — нет данных.
  Future<List<int>> _buildSpark(String deviceId) async {
    final to = DateTime.now().toUtc();
    final from = to.subtract(const Duration(hours: sparkHours));
    final rows = await storage.measurements(
      deviceId: deviceId,
      fromUtc: from,
      toUtc: to,
    );
    final span = to.difference(from).inMilliseconds;
    final sums = List<int>.filled(sparkBuckets, 0);
    final counts = List<int>.filled(sparkBuckets, 0);
    for (final r in rows) {
      final i =
          ((r.timeUtc.difference(from).inMilliseconds / span) * sparkBuckets)
              .floor()
              .clamp(0, sparkBuckets - 1);
      sums[i] += r.co2;
      counts[i]++;
    }
    return [
      for (var i = 0; i < sparkBuckets; i++)
        counts[i] == 0 ? -1 : (sums[i] / counts[i]).round(),
    ];
  }
}
