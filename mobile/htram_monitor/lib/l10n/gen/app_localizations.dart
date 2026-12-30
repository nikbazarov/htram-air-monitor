import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'HTRAM Monitor'**
  String get appTitle;

  /// No description provided for @connectTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect sensor'**
  String get connectTitle;

  /// No description provided for @connectHint.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth on the phone. Double-press the top button of the sensor: the Bluetooth icon should blink.'**
  String get connectHint;

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get scan;

  /// No description provided for @scanAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get scanAgain;

  /// No description provided for @scanStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get scanStop;

  /// No description provided for @scanning.
  ///
  /// In en, this message translates to:
  /// **'Searching for sensors…'**
  String get scanning;

  /// No description provided for @noDevicesFound.
  ///
  /// In en, this message translates to:
  /// **'No HTRAM sensors found. Make sure the sensor is in pairing mode and nearby.'**
  String get noDevicesFound;

  /// No description provided for @foundDevices.
  ///
  /// In en, this message translates to:
  /// **'Found sensors'**
  String get foundDevices;

  /// No description provided for @savedDevices.
  ///
  /// In en, this message translates to:
  /// **'Previous sensors'**
  String get savedDevices;

  /// No description provided for @rssi.
  ///
  /// In en, this message translates to:
  /// **'{rssi} dBm'**
  String rssi(int rssi);

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @lastConnected.
  ///
  /// In en, this message translates to:
  /// **'Last connected {date}'**
  String lastConnected(String date);

  /// No description provided for @permissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission needed'**
  String get permissionsTitle;

  /// No description provided for @permissionsBody.
  ///
  /// In en, this message translates to:
  /// **'The app uses Bluetooth only to find the sensor and read its measurements. Data stays on this device.'**
  String get permissionsBody;

  /// No description provided for @permissionsBodyLegacy.
  ///
  /// In en, this message translates to:
  /// **'On this Android version, scanning for Bluetooth devices requires the location permission. Location is not stored or used.'**
  String get permissionsBodyLegacy;

  /// No description provided for @grantPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get grantPermission;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @errBluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off. Turn it on and try again.'**
  String get errBluetoothOff;

  /// No description provided for @errBluetoothUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device does not support Bluetooth Low Energy.'**
  String get errBluetoothUnsupported;

  /// No description provided for @errBluetoothUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth access is not allowed for the app. Allow it in system settings.'**
  String get errBluetoothUnauthorized;

  /// No description provided for @errPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission was not granted. Searching for the sensor is impossible without it.'**
  String get errPermissionDenied;

  /// No description provided for @errLocationServicesOff.
  ///
  /// In en, this message translates to:
  /// **'Location services are off. On this Android version they are required for Bluetooth search.'**
  String get errLocationServicesOff;

  /// No description provided for @errScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed.'**
  String get errScanFailed;

  /// No description provided for @errConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the sensor. Move closer and check pairing mode.'**
  String get errConnectFailed;

  /// No description provided for @errIncompatible.
  ///
  /// In en, this message translates to:
  /// **'This device does not look like an HTRAM sensor: the required Bluetooth service was not found.'**
  String get errIncompatible;

  /// No description provided for @errConnectionLost.
  ///
  /// In en, this message translates to:
  /// **'Connection lost.'**
  String get errConnectionLost;

  /// No description provided for @stateIdle.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get stateIdle;

  /// No description provided for @stateScanning.
  ///
  /// In en, this message translates to:
  /// **'Searching'**
  String get stateScanning;

  /// No description provided for @stateConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get stateConnecting;

  /// No description provided for @stateInitializing.
  ///
  /// In en, this message translates to:
  /// **'Initializing…'**
  String get stateInitializing;

  /// No description provided for @stateConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get stateConnected;

  /// No description provided for @stateReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting (attempt {n})…'**
  String stateReconnecting(int n);

  /// No description provided for @stateDisconnecting.
  ///
  /// In en, this message translates to:
  /// **'Disconnecting…'**
  String get stateDisconnecting;

  /// No description provided for @stateError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get stateError;

  /// No description provided for @monitorTitle.
  ///
  /// In en, this message translates to:
  /// **'Monitor'**
  String get monitorTitle;

  /// No description provided for @co2.
  ///
  /// In en, this message translates to:
  /// **'CO₂'**
  String get co2;

  /// No description provided for @temperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperature;

  /// No description provided for @humidity.
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get humidity;

  /// No description provided for @battery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get battery;

  /// No description provided for @charging.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get charging;

  /// No description provided for @unitPpm.
  ///
  /// In en, this message translates to:
  /// **'ppm'**
  String get unitPpm;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data yet'**
  String get noData;

  /// No description provided for @lastResponse.
  ///
  /// In en, this message translates to:
  /// **'Last response: {time}'**
  String lastResponse(String time);

  /// No description provided for @secondsAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} s ago'**
  String secondsAgo(int n);

  /// No description provided for @staleData.
  ///
  /// In en, this message translates to:
  /// **'Data is stale — no response from the sensor'**
  String get staleData;

  /// No description provided for @timeSyncSent.
  ///
  /// In en, this message translates to:
  /// **'Clock sync sent, not confirmed'**
  String get timeSyncSent;

  /// No description provided for @timeSyncConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Sensor clock synced (UTC)'**
  String get timeSyncConfirmed;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @reconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnect;

  /// No description provided for @co2Good.
  ///
  /// In en, this message translates to:
  /// **'Below 800 ppm'**
  String get co2Good;

  /// No description provided for @co2Moderate.
  ///
  /// In en, this message translates to:
  /// **'800–1200 ppm'**
  String get co2Moderate;

  /// No description provided for @co2High.
  ///
  /// In en, this message translates to:
  /// **'Above 1200 ppm — consider ventilating'**
  String get co2High;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @period24h.
  ///
  /// In en, this message translates to:
  /// **'24 h'**
  String get period24h;

  /// No description provided for @period7d.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get period7d;

  /// No description provided for @period30d.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get period30d;

  /// No description provided for @periodAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get periodAll;

  /// No description provided for @sourceAll.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get sourceAll;

  /// No description provided for @sourceLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get sourceLive;

  /// No description provided for @sourceHistory.
  ///
  /// In en, this message translates to:
  /// **'Sensor memory'**
  String get sourceHistory;

  /// No description provided for @noMeasurements.
  ///
  /// In en, this message translates to:
  /// **'No measurements for this period.'**
  String get noMeasurements;

  /// No description provided for @recordsCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{no records} =1{1 record} other{{n} records}}'**
  String recordsCount(int n);

  /// No description provided for @downloadHistory.
  ///
  /// In en, this message translates to:
  /// **'Download from sensor'**
  String get downloadHistory;

  /// No description provided for @downloadNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connect the sensor to download its memory.'**
  String get downloadNeedsConnection;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @historyRunning.
  ///
  /// In en, this message translates to:
  /// **'Downloading: block {blocks}, received {received}'**
  String historyRunning(int blocks, int received);

  /// No description provided for @historyComplete.
  ///
  /// In en, this message translates to:
  /// **'Download complete: {received} received, {added} new'**
  String historyComplete(int received, int added);

  /// No description provided for @historyIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Download incomplete ({reason}): {received} received, {added} new saved'**
  String historyIncomplete(String reason, int received, int added);

  /// No description provided for @reasonCancelled.
  ///
  /// In en, this message translates to:
  /// **'cancelled'**
  String get reasonCancelled;

  /// No description provided for @reasonTimeout.
  ///
  /// In en, this message translates to:
  /// **'no response from the sensor'**
  String get reasonTimeout;

  /// No description provided for @reasonFailed.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get reasonFailed;

  /// No description provided for @reasonDisconnected.
  ///
  /// In en, this message translates to:
  /// **'connection lost'**
  String get reasonDisconnected;

  /// No description provided for @historyDatesNote.
  ///
  /// In en, this message translates to:
  /// **'Without sync the sensor clock starts at 2021-01-01. If the log contains the moment of sync, earlier dates are recalculated approximately; otherwise they stay as the sensor recorded them.'**
  String get historyDatesNote;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @exportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to export.'**
  String get exportEmpty;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @zoomReset.
  ///
  /// In en, this message translates to:
  /// **'Whole period'**
  String get zoomReset;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @pollInterval.
  ///
  /// In en, this message translates to:
  /// **'Polling interval'**
  String get pollInterval;

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'{n} s'**
  String seconds(int n);

  /// No description provided for @sensorSettings.
  ///
  /// In en, this message translates to:
  /// **'Sensor settings'**
  String get sensorSettings;

  /// No description provided for @alarmSound.
  ///
  /// In en, this message translates to:
  /// **'Alarm sound'**
  String get alarmSound;

  /// No description provided for @alarmSoundHint.
  ///
  /// In en, this message translates to:
  /// **'The sensor beeps when CO₂ is above its alarm threshold. The setting is stored in the sensor.'**
  String get alarmSoundHint;

  /// No description provided for @alarmSoundNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connect the sensor to change this setting.'**
  String get alarmSoundNeedsConnection;

  /// No description provided for @alarmSoundReading.
  ///
  /// In en, this message translates to:
  /// **'Reading from the sensor…'**
  String get alarmSoundReading;

  /// No description provided for @alarmSoundUnknown.
  ///
  /// In en, this message translates to:
  /// **'The sensor did not report its state.'**
  String get alarmSoundUnknown;

  /// No description provided for @alarmSoundFailed.
  ///
  /// In en, this message translates to:
  /// **'The sensor did not confirm the change.'**
  String get alarmSoundFailed;

  /// No description provided for @deviceName.
  ///
  /// In en, this message translates to:
  /// **'Sensor name'**
  String get deviceName;

  /// No description provided for @deviceNameHint.
  ///
  /// In en, this message translates to:
  /// **'Shown instead of the Bluetooth name'**
  String get deviceNameHint;

  /// No description provided for @forgetDevice.
  ///
  /// In en, this message translates to:
  /// **'Forget sensor'**
  String get forgetDevice;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @localData.
  ///
  /// In en, this message translates to:
  /// **'Local data'**
  String get localData;

  /// No description provided for @localDataCounts.
  ///
  /// In en, this message translates to:
  /// **'Live: {live}, sensor memory: {history}'**
  String localDataCounts(int live, int history);

  /// No description provided for @deleteAllData.
  ///
  /// In en, this message translates to:
  /// **'Delete all measurements'**
  String get deleteAllData;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all measurements?'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'All saved measurements will be removed from this device. This cannot be undone.'**
  String get deleteConfirmBody;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// No description provided for @rawPackets.
  ///
  /// In en, this message translates to:
  /// **'Log raw packets'**
  String get rawPackets;

  /// No description provided for @rawPacketsHint.
  ///
  /// In en, this message translates to:
  /// **'Applies to the next connection'**
  String get rawPacketsHint;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @emptyLog.
  ///
  /// In en, this message translates to:
  /// **'Log is empty'**
  String get emptyLog;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'Unofficial local client for the Honeywell HTRAM-V1-W. The protocol is reverse-engineered; behaviour of a particular firmware is not guaranteed.'**
  String get aboutBody;

  /// No description provided for @historyRestored.
  ///
  /// In en, this message translates to:
  /// **'Dates of {n} records made before clock sync were recalculated from the clock jump (about ±1 min).'**
  String historyRestored(int n);

  /// No description provided for @emptyPeriodLatest.
  ///
  /// In en, this message translates to:
  /// **'No measurements for this period. Latest record: {date}.'**
  String emptyPeriodLatest(String date);

  /// No description provided for @showAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get showAll;

  /// No description provided for @restoredMark.
  ///
  /// In en, this message translates to:
  /// **'date restored'**
  String get restoredMark;

  /// No description provided for @humComfort.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get humComfort;

  /// No description provided for @humDry.
  ///
  /// In en, this message translates to:
  /// **'Dry'**
  String get humDry;

  /// No description provided for @humVeryDry.
  ///
  /// In en, this message translates to:
  /// **'Very dry'**
  String get humVeryDry;

  /// No description provided for @humHumid.
  ///
  /// In en, this message translates to:
  /// **'Humid'**
  String get humHumid;

  /// No description provided for @humVeryHumid.
  ///
  /// In en, this message translates to:
  /// **'Very humid'**
  String get humVeryHumid;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
