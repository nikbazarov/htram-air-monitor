import 'package:material_ui/material_ui.dart';

import '../common.dart';
import 'device_controller.dart';

/// Звук тревоги: показывает состояние, прочитанное из датчика.
class AlarmSoundTile extends StatelessWidget {
  const AlarmSoundTile(this.device, {super.key});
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
