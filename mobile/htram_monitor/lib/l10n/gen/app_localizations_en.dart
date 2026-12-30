// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'HTRAM Monitor';

  @override
  String get connectTitle => 'Connect sensor';

  @override
  String get connectHint =>
      'Turn on Bluetooth on the phone. Double-press the top button of the sensor: the Bluetooth icon should blink.';

  @override
  String get scan => 'Search';

  @override
  String get scanAgain => 'Search again';

  @override
  String get scanStop => 'Stop';

  @override
  String get scanning => 'Searching for sensors…';

  @override
  String get noDevicesFound =>
      'No HTRAM sensors found. Make sure the sensor is in pairing mode and nearby.';

  @override
  String get foundDevices => 'Found sensors';

  @override
  String get savedDevices => 'Previous sensors';

  @override
  String rssi(int rssi) {
    return '$rssi dBm';
  }

  @override
  String get connect => 'Connect';

  @override
  String lastConnected(String date) {
    return 'Last connected $date';
  }

  @override
  String get permissionsTitle => 'Bluetooth permission needed';

  @override
  String get permissionsBody =>
      'The app uses Bluetooth only to find the sensor and read its measurements. Data stays on this device.';

  @override
  String get permissionsBodyLegacy =>
      'On this Android version, scanning for Bluetooth devices requires the location permission. Location is not stored or used.';

  @override
  String get grantPermission => 'Allow';

  @override
  String get openSettings => 'Open settings';

  @override
  String get retry => 'Retry';

  @override
  String get errBluetoothOff => 'Bluetooth is off. Turn it on and try again.';

  @override
  String get errBluetoothUnsupported =>
      'This device does not support Bluetooth Low Energy.';

  @override
  String get errBluetoothUnauthorized =>
      'Bluetooth access is not allowed for the app. Allow it in system settings.';

  @override
  String get errPermissionDenied =>
      'Permission was not granted. Searching for the sensor is impossible without it.';

  @override
  String get errLocationServicesOff =>
      'Location services are off. On this Android version they are required for Bluetooth search.';

  @override
  String get errScanFailed => 'Search failed.';

  @override
  String get errConnectFailed =>
      'Could not connect to the sensor. Move closer and check pairing mode.';

  @override
  String get errIncompatible =>
      'This device does not look like an HTRAM sensor: the required Bluetooth service was not found.';

  @override
  String get errConnectionLost => 'Connection lost.';

  @override
  String get stateIdle => 'Disconnected';

  @override
  String get stateScanning => 'Searching';

  @override
  String get stateConnecting => 'Connecting…';

  @override
  String get stateInitializing => 'Initializing…';

  @override
  String get stateConnected => 'Connected';

  @override
  String stateReconnecting(int n) {
    return 'Reconnecting (attempt $n)…';
  }

  @override
  String get stateDisconnecting => 'Disconnecting…';

  @override
  String get stateError => 'Error';

  @override
  String get monitorTitle => 'Monitor';

  @override
  String get co2 => 'CO₂';

  @override
  String get temperature => 'Temperature';

  @override
  String get humidity => 'Humidity';

  @override
  String get battery => 'Battery';

  @override
  String get charging => 'Charging';

  @override
  String get unitPpm => 'ppm';

  @override
  String get noData => 'No data yet';

  @override
  String lastResponse(String time) {
    return 'Last response: $time';
  }

  @override
  String secondsAgo(int n) {
    return '$n s ago';
  }

  @override
  String get staleData => 'Data is stale — no response from the sensor';

  @override
  String get timeSyncSent => 'Clock sync sent, not confirmed';

  @override
  String get timeSyncConfirmed => 'Sensor clock synced (UTC)';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get co2Good => 'Below 800 ppm';

  @override
  String get co2Moderate => '800–1200 ppm';

  @override
  String get co2High => 'Above 1200 ppm — consider ventilating';

  @override
  String get historyTitle => 'History';

  @override
  String get period24h => '24 h';

  @override
  String get period7d => '7 days';

  @override
  String get period30d => '30 days';

  @override
  String get periodAll => 'All';

  @override
  String get sourceAll => 'All sources';

  @override
  String get sourceLive => 'Live';

  @override
  String get sourceHistory => 'Sensor memory';

  @override
  String get noMeasurements => 'No measurements for this period.';

  @override
  String recordsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n records',
      one: '1 record',
      zero: 'no records',
    );
    return '$_temp0';
  }

  @override
  String get downloadHistory => 'Download from sensor';

  @override
  String get downloadNeedsConnection =>
      'Connect the sensor to download its memory.';

  @override
  String get cancel => 'Cancel';

  @override
  String historyRunning(int blocks, int received) {
    return 'Downloading: block $blocks, received $received';
  }

  @override
  String historyComplete(int received, int added) {
    return 'Download complete: $received received, $added new';
  }

  @override
  String historyIncomplete(String reason, int received, int added) {
    return 'Download incomplete ($reason): $received received, $added new saved';
  }

  @override
  String get reasonCancelled => 'cancelled';

  @override
  String get reasonTimeout => 'no response from the sensor';

  @override
  String get reasonFailed => 'error';

  @override
  String get reasonDisconnected => 'connection lost';

  @override
  String get historyDatesNote =>
      'Without sync the sensor clock starts at 2021-01-01. If the log contains the moment of sync, earlier dates are recalculated approximately; otherwise they stay as the sensor recorded them.';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get exportEmpty => 'Nothing to export.';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get zoomReset => 'Whole period';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get pollInterval => 'Polling interval';

  @override
  String seconds(int n) {
    return '$n s';
  }

  @override
  String get sensorSettings => 'Sensor settings';

  @override
  String get alarmSound => 'Alarm sound';

  @override
  String get alarmSoundHint =>
      'The sensor beeps when CO₂ is above its alarm threshold. The setting is stored in the sensor.';

  @override
  String get alarmSoundNeedsConnection =>
      'Connect the sensor to change this setting.';

  @override
  String get alarmSoundReading => 'Reading from the sensor…';

  @override
  String get alarmSoundUnknown => 'The sensor did not report its state.';

  @override
  String get alarmSoundFailed => 'The sensor did not confirm the change.';

  @override
  String get deviceName => 'Sensor name';

  @override
  String get deviceNameHint => 'Shown instead of the Bluetooth name';

  @override
  String get forgetDevice => 'Forget sensor';

  @override
  String get save => 'Save';

  @override
  String get localData => 'Local data';

  @override
  String localDataCounts(int live, int history) {
    return 'Live: $live, sensor memory: $history';
  }

  @override
  String get deleteAllData => 'Delete all measurements';

  @override
  String get deleteConfirmTitle => 'Delete all measurements?';

  @override
  String get deleteConfirmBody =>
      'All saved measurements will be removed from this device. This cannot be undone.';

  @override
  String get delete => 'Delete';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get rawPackets => 'Log raw packets';

  @override
  String get rawPacketsHint => 'Applies to the next connection';

  @override
  String get clear => 'Clear';

  @override
  String get emptyLog => 'Log is empty';

  @override
  String get about => 'About';

  @override
  String get aboutBody =>
      'Unofficial local client for the Honeywell HTRAM-V1-W. The protocol is reverse-engineered; behaviour of a particular firmware is not guaranteed.';

  @override
  String historyRestored(int n) {
    return 'Dates of $n records made before clock sync were recalculated from the clock jump (about ±1 min).';
  }

  @override
  String emptyPeriodLatest(String date) {
    return 'No measurements for this period. Latest record: $date.';
  }

  @override
  String get showAll => 'Show all';

  @override
  String get restoredMark => 'date restored';

  @override
  String get humComfort => 'Comfortable';

  @override
  String get humDry => 'Dry';

  @override
  String get humVeryDry => 'Very dry';

  @override
  String get humHumid => 'Humid';

  @override
  String get humVeryHumid => 'Very humid';
}
