import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../data/models.dart';
import '../../l10n/gen/app_localizations.dart';
import '../common.dart';
import '../device/device_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<SavedDevice> _devices = const [];
  ({int live, int history})? _counts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  Future<void> _reload() async {
    final s = AppScope.of(context).storage;
    final devices = await s.devices();
    final counts = await s.counts();
    if (mounted) {
      setState(() {
        _devices = devices;
        _counts = counts;
      });
    }
  }

  Future<void> _rename(SavedDevice dev) async {
    final l = context.l10n;
    final ctrl = TextEditingController(text: dev.alias ?? '');
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.deviceName),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(
            hintText: dev.name,
            helperText: l.deviceNameHint,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: Text(l.save),
          ),
        ],
      ),
    );
    if (res == null || !mounted) return;
    await AppScope.of(context).storage
        .setDeviceAlias(dev.id, res.isEmpty ? null : res);
    _reload();
  }

  Future<void> _deleteAll() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.deleteConfirmTitle),
        content: Text(l.deleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(c).colorScheme.error,
              foregroundColor: Theme.of(c).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppScope.of(context).storage.deleteAllMeasurements();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scope = AppScope.of(context);
    final d = scope.device;
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([d, scope.settings]),
        builder: (context, _) => ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(l.language),
              trailing: DropdownButton<String>(
                value: scope.settings.locale?.languageCode ?? 'system',
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(
                    value: 'system',
                    child: Text(l.languageSystem),
                  ),
                  for (final loc in AppLocalizations.supportedLocales)
                    DropdownMenuItem(
                      value: loc.languageCode,
                      child: Text(_nativeName(loc.languageCode)),
                    ),
                ],
                onChanged: (v) => scope.settings.setLocale(
                  v == null || v == 'system' ? null : Locale(v),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(l.pollInterval),
              trailing: DropdownButton<int>(
                value: d.pollInterval.inSeconds,
                underline: const SizedBox.shrink(),
                items: [
                  for (final s in const [5, 10, 30, 60])
                    DropdownMenuItem(value: s, child: Text(l.seconds(s))),
                ],
                onChanged: (v) =>
                    v == null ? null : d.setPollInterval(Duration(seconds: v)),
              ),
            ),
            const Divider(),
            _Header(l.sensorSettings),
            _AlarmSoundTile(d),
            if (_devices.isNotEmpty) ...[
              const Divider(),
              _Header(l.savedDevices),
              for (final dev in _devices)
                ListTile(
                  leading: const Icon(Icons.sensors),
                  title: Text(dev.displayName),
                  subtitle: Text(dev.name),
                  onTap: () => _rename(dev),
                  trailing: IconButton(
                    tooltip: l.forgetDevice,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await scope.storage.deleteDevice(dev.id);
                      _reload();
                    },
                  ),
                ),
            ],
            const Divider(),
            _Header(l.localData),
            if (_counts != null)
              ListTile(
                leading: const Icon(Icons.storage),
                title: Text(l.localDataCounts(_counts!.live, _counts!.history)),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_forever,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                l.deleteAllData,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: _deleteAll,
            ),
            const Divider(),
            _Header(l.diagnostics),
            SwitchListTile(
              secondary: const Icon(Icons.bug_report_outlined),
              title: Text(l.rawPackets),
              subtitle: Text(l.rawPacketsHint),
              value: d.rawDiagnostics,
              onChanged: d.setRawDiagnostics,
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(l.diagnostics),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const _DiagnosticsScreen(),
                ),
              ),
            ),
            const Divider(),
            AboutListTile(
              icon: const Icon(Icons.info_outline),
              applicationName: l.appTitle,
              applicationVersion: '0.1.0',
              aboutBoxChildren: [Text(l.aboutBody)],
              child: Text(l.about),
            ),
          ],
        ),
      ),
    );
  }

  static String _nativeName(String code) => switch (code) {
    'ru' => 'Русский',
    'en' => 'English',
    _ => code,
  };
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

/// Звук тревоги: показывает состояние, прочитанное из датчика.
class _AlarmSoundTile extends StatelessWidget {
  const _AlarmSoundTile(this.device);
  final DeviceController device;

  Future<void> _set(BuildContext context, bool enabled) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = context.l10n.alarmSoundFailed;
    if (!await device.setAlarmSound(enabled)) {
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final d = device;
    final sound = d.alarmSound;
    final icon = Icon(
      sound == false
          ? Icons.notifications_off_outlined
          : Icons.notifications_active_outlined,
    );
    if (sound == null) {
      return ListTile(
        leading: icon,
        title: Text(l.alarmSound),
        subtitle: Text(
          !d.isConnected
              ? l.alarmSoundNeedsConnection
              : d.alarmSoundBusy
              ? l.alarmSoundReading
              : l.alarmSoundUnknown,
        ),
        trailing: d.isConnected
            ? IconButton(
                tooltip: l.retry,
                icon: const Icon(Icons.refresh),
                onPressed: d.canChangeAlarmSound ? d.refreshAlarmSound : null,
              )
            : null,
      );
    }
    return SwitchListTile(
      secondary: icon,
      title: Text(l.alarmSound),
      subtitle: Text(l.alarmSoundHint),
      value: sound,
      onChanged: d.canChangeAlarmSound ? (v) => _set(context, v) : null,
    );
  }
}

class _DiagnosticsScreen extends StatelessWidget {
  const _DiagnosticsScreen();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final d = AppScope.of(context).device;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final items = d.diagnostics;
        return Scaffold(
          appBar: AppBar(
            title: Text(l.diagnostics),
            actions: [
              TextButton(onPressed: d.clearDiagnostics, child: Text(l.clear)),
            ],
          ),
          body: items.isEmpty
              ? Center(child: Text(l.emptyLog))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (c, i) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    child: SelectableText(
                      '${formatLocalTime(c, items[i].time)}  ${items[i].text}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
