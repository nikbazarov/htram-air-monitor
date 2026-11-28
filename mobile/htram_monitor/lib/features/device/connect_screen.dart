import 'dart:io' show Platform;

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../ble/permissions.dart';
import '../../data/models.dart';
import '../common.dart';
import '../history/history_screen.dart';
import '../settings/settings_screen.dart';
import 'device_controller.dart';
import 'monitor_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  List<SavedDevice> _saved = const [];
  bool _legacyAndroid = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reloadSaved();
    AppScope.of(context).device.permissions
        .requiresLocationServices()
        .then((v) => mounted ? setState(() => _legacyAndroid = v) : null);
  }

  Future<void> _reloadSaved() async {
    final list = await AppScope.of(context).storage.devices();
    if (mounted) setState(() => _saved = list);
  }

  Future<void> _connect(String id, String name) async {
    final d = AppScope.of(context).device;
    final ok = await d.connect(id, name);
    if (!mounted || !ok) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MonitorScreen()));
    // Уход с экрана монитора — ручное отключение (SPEC, сценарий 6).
    await d.disconnect();
    _reloadSaved();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final d = AppScope.of(context).device;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.connectTitle),
        actions: [
          IconButton(
            tooltip: l.historyTitle,
            icon: const Icon(Icons.show_chart),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
            ),
          ),
          IconButton(
            tooltip: l.settingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
              _reloadSaved();
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: d,
        builder: (context, _) {
          final busy =
              d.state == ConnState.connecting ||
              d.state == ConnState.initializing;
          final scanning = d.state == ConnState.scanning;
          final needPermission =
              Platform.isAndroid &&
              d.permission != null &&
              d.permission != PermissionState.granted;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _HintCard(text: l.connectHint),
              const SizedBox(height: 16),
              if (needPermission) ...[
                _PermissionCard(
                  legacy: _legacyAndroid,
                  permanentlyDenied:
                      d.permission == PermissionState.permanentlyDenied,
                  onGrant: d.requestPermissions,
                  onSettings: d.permissions.openSettings,
                ),
                const SizedBox(height: 16),
              ],
              if (d.bleStatus == BleStatus.unauthorized && !needPermission) ...[
                ErrorBanner(
                  text: l.errBluetoothUnauthorized,
                  actions: [
                    if (Platform.isIOS || Platform.isAndroid)
                      TextButton(
                        onPressed: d.permissions.openSettings,
                        child: Text(l.openSettings),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (d.state == ConnState.error && d.error != null) ...[
                ErrorBanner(
                  text: errorText(l, d.error!),
                  actions: [
                    if (d.error == DeviceError.permissionDenied ||
                        d.error == DeviceError.bluetoothUnauthorized)
                      TextButton(
                        onPressed: d.permissions.openSettings,
                        child: Text(l.openSettings),
                      ),
                    TextButton(onPressed: d.startScan, child: Text(l.retry)),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: scanning
                        ? OutlinedButton.icon(
                            onPressed: d.stopScan,
                            icon: const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            label: Text(l.scanStop),
                          )
                        : FilledButton.icon(
                            onPressed: busy ? null : d.startScan,
                            icon: const Icon(Icons.bluetooth_searching),
                            label: Text(
                              d.scanResults.isEmpty ? l.scan : l.scanAgain,
                            ),
                          ),
                  ),
                ],
              ),
              if (busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(stateText(l, d), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 24),
              if (scanning || d.scanResults.isNotEmpty)
                _SectionTitle(l.foundDevices),
              if (scanning && d.scanResults.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l.scanning, textAlign: TextAlign.center),
                ),
              if (!scanning &&
                  d.scanResults.isEmpty &&
                  d.state == ConnState.idle &&
                  d.scanFinished)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l.noDevicesFound, textAlign: TextAlign.center),
                ),
              for (final e in d.scanResults)
                Card(
                  child: ListTile(
                    leading: _RssiIcon(e.rssi),
                    title: Text(_aliasFor(e.id) ?? e.name),
                    subtitle: Text('${e.name} · ${l.rssi(e.rssi)}'),
                    trailing: FilledButton.tonal(
                      onPressed: busy ? null : () => _connect(e.id, e.name),
                      child: Text(l.connect),
                    ),
                  ),
                ),
              if (_saved.isNotEmpty) ...[
                const SizedBox(height: 24),
                _SectionTitle(l.savedDevices),
                for (final s in _saved)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(s.displayName),
                      subtitle: s.lastConnectedUtc == null
                          ? null
                          : Text(
                              l.lastConnected(
                                formatLocalDateTime(
                                  context,
                                  s.lastConnectedUtc!,
                                ),
                              ),
                            ),
                      trailing: TextButton(
                        onPressed: busy ? null : () => _connect(s.id, s.name),
                        child: Text(l.connect),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  String? _aliasFor(String id) {
    for (final s in _saved) {
      if (s.id == id && s.alias != null && s.alias!.isNotEmpty) return s.alias;
    }
    return null;
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            Icons.sensors,
            size: 40,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.legacy,
    required this.permanentlyDenied,
    required this.onGrant,
    required this.onSettings,
  });

  final bool legacy;
  final bool permanentlyDenied;
  final VoidCallback onGrant;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.permissionsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(l.permissionsBody),
            if (legacy) ...[
              const SizedBox(height: 8),
              Text(l.permissionsBodyLegacy),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: permanentlyDenied
                  ? FilledButton(
                      onPressed: onSettings,
                      child: Text(l.openSettings),
                    )
                  : FilledButton(
                      onPressed: onGrant,
                      child: Text(l.grantPermission),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RssiIcon extends StatelessWidget {
  const _RssiIcon(this.rssi);
  final int rssi;
  @override
  Widget build(BuildContext context) => Icon(
    rssi > -60
        ? Icons.signal_cellular_alt
        : rssi > -80
        ? Icons.signal_cellular_alt_2_bar
        : Icons.signal_cellular_alt_1_bar,
  );
}
