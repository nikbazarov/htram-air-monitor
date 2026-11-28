import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

enum PermissionState { granted, denied, permanentlyDenied }

/// Runtime-разрешения для BLE.
///
/// Android 12+: BLUETOOTH_SCAN и BLUETOOTH_CONNECT.
/// Android 8–11: геолокация (иначе сканирование не возвращает устройства).
/// iOS/macOS: системный диалог появляется при первом обращении к Bluetooth,
/// состояние приходит через `BleStatus.unauthorized`.
class BlePermissions {
  int? _sdkInt;

  Future<int> androidSdk() async =>
      _sdkInt ??= (await DeviceInfoPlugin().androidInfo).version.sdkInt;

  /// Нужно ли включать службы геолокации для сканирования.
  Future<bool> requiresLocationServices() async =>
      Platform.isAndroid && await androidSdk() < 31;

  Future<List<Permission>> _required() async {
    if (!Platform.isAndroid) return const [];
    return await androidSdk() >= 31
        ? [Permission.bluetoothScan, Permission.bluetoothConnect]
        : [Permission.locationWhenInUse];
  }

  Future<PermissionState> check() async =>
      _fold([for (final p in await _required()) await p.status]);

  Future<PermissionState> request() async {
    final req = await _required();
    if (req.isEmpty) return PermissionState.granted;
    final res = await req.request();
    return _fold(res.values.toList());
  }

  PermissionState _fold(List<PermissionStatus> s) {
    if (s.any((x) => x.isPermanentlyDenied)) {
      return PermissionState.permanentlyDenied;
    }
    if (s.every((x) => x.isGranted || x.isLimited)) {
      return PermissionState.granted;
    }
    return PermissionState.denied;
  }

  /// На macOS у permission_handler нет реализации — возвращаем false.
  Future<bool> openSettings() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
