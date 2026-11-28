import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import 'device/device_controller.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  String get localeName => Localizations.localeOf(this).toLanguageTag();
}

String formatLocalDateTime(BuildContext c, DateTime utc) =>
    DateFormat.yMd(c.localeName).add_Hms().format(utc.toLocal());

String formatLocalTime(BuildContext c, DateTime t) =>
    DateFormat.Hms(c.localeName).format(t.toLocal());

String errorText(AppLocalizations l, DeviceError e) => switch (e) {
  DeviceError.bluetoothOff => l.errBluetoothOff,
  DeviceError.bluetoothUnsupported => l.errBluetoothUnsupported,
  DeviceError.bluetoothUnauthorized => l.errBluetoothUnauthorized,
  DeviceError.permissionDenied => l.errPermissionDenied,
  DeviceError.locationServicesOff => l.errLocationServicesOff,
  DeviceError.scanFailed => l.errScanFailed,
  DeviceError.connectFailed => l.errConnectFailed,
  DeviceError.incompatibleDevice => l.errIncompatible,
  DeviceError.connectionLost => l.errConnectionLost,
};

String stateText(AppLocalizations l, DeviceController d) => switch (d.state) {
  ConnState.idle => l.stateIdle,
  ConnState.scanning => l.stateScanning,
  ConnState.connecting => l.stateConnecting,
  ConnState.initializing => l.stateInitializing,
  ConnState.connected => l.stateConnected,
  ConnState.reconnecting => l.stateReconnecting(d.reconnectAttempt),
  ConnState.disconnecting => l.stateDisconnecting,
  ConnState.error => l.stateError,
};

/// Карточка ошибки с действием.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.text, this.actions = const []});
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: cs.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(color: cs.onErrorContainer),
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(alignment: WrapAlignment.end, spacing: 8, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}
