// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'HTRAM Monitor';

  @override
  String get connectTitle => 'Подключение датчика';

  @override
  String get connectHint =>
      'Включите Bluetooth на телефоне. Дважды нажмите верхнюю кнопку датчика: значок Bluetooth должен мигать.';

  @override
  String get scan => 'Искать';

  @override
  String get scanAgain => 'Искать снова';

  @override
  String get scanStop => 'Остановить';

  @override
  String get scanning => 'Поиск датчиков…';

  @override
  String get noDevicesFound =>
      'Датчики HTRAM не найдены. Убедитесь, что датчик в режиме подключения и рядом.';

  @override
  String get foundDevices => 'Найденные датчики';

  @override
  String get savedDevices => 'Ранее подключённые';

  @override
  String rssi(int rssi) {
    return '$rssi дБм';
  }

  @override
  String get connect => 'Подключить';

  @override
  String lastConnected(String date) {
    return 'Последнее подключение $date';
  }

  @override
  String get permissionsTitle => 'Нужно разрешение Bluetooth';

  @override
  String get permissionsBody =>
      'Приложение использует Bluetooth только чтобы найти датчик и прочитать измерения. Данные остаются на устройстве.';

  @override
  String get permissionsBodyLegacy =>
      'На этой версии Android поиск Bluetooth-устройств требует разрешения на геолокацию. Местоположение не сохраняется и не используется.';

  @override
  String get grantPermission => 'Разрешить';

  @override
  String get openSettings => 'Открыть настройки';

  @override
  String get retry => 'Повторить';

  @override
  String get errBluetoothOff => 'Bluetooth выключен. Включите его и повторите.';

  @override
  String get errBluetoothUnsupported =>
      'Устройство не поддерживает Bluetooth Low Energy.';

  @override
  String get errBluetoothUnauthorized =>
      'Приложению запрещён доступ к Bluetooth. Разрешите его в системных настройках.';

  @override
  String get errPermissionDenied =>
      'Разрешение не выдано. Без него поиск датчика невозможен.';

  @override
  String get errLocationServicesOff =>
      'Геолокация выключена. На этой версии Android она нужна для поиска Bluetooth-устройств.';

  @override
  String get errScanFailed => 'Не удалось выполнить поиск.';

  @override
  String get errConnectFailed =>
      'Не удалось подключиться к датчику. Подойдите ближе и проверьте режим подключения.';

  @override
  String get errIncompatible =>
      'Устройство не похоже на датчик HTRAM: нужный Bluetooth-сервис не найден.';

  @override
  String get errConnectionLost => 'Соединение потеряно.';

  @override
  String get stateIdle => 'Не подключено';

  @override
  String get stateScanning => 'Поиск';

  @override
  String get stateConnecting => 'Подключение…';

  @override
  String get stateInitializing => 'Инициализация…';

  @override
  String get stateConnected => 'Подключено';

  @override
  String stateReconnecting(int n) {
    return 'Переподключение (попытка $n)…';
  }

  @override
  String get stateDisconnecting => 'Отключение…';

  @override
  String get stateError => 'Ошибка';

  @override
  String get monitorTitle => 'Монитор';

  @override
  String get co2 => 'CO₂';

  @override
  String get temperature => 'Температура';

  @override
  String get humidity => 'Влажность';

  @override
  String get battery => 'Батарея';

  @override
  String get charging => 'Заряжается';

  @override
  String get unitPpm => 'ppm';

  @override
  String get noData => 'Данных пока нет';

  @override
  String lastResponse(String time) {
    return 'Последний ответ: $time';
  }

  @override
  String secondsAgo(int n) {
    return '$n с назад';
  }

  @override
  String get staleData => 'Данные устарели — датчик не отвечает';

  @override
  String get timeSyncSent => 'Время отправлено, без подтверждения';

  @override
  String get timeSyncConfirmed => 'Часы датчика синхронизированы (UTC)';

  @override
  String get disconnect => 'Отключить';

  @override
  String get reconnect => 'Подключить снова';

  @override
  String get co2Good => 'Ниже 800 ppm';

  @override
  String get co2Moderate => '800–1200 ppm';

  @override
  String get co2High => 'Выше 1200 ppm — стоит проветрить';

  @override
  String get historyTitle => 'История';

  @override
  String get period24h => '24 ч';

  @override
  String get period7d => '7 дней';

  @override
  String get period30d => '30 дней';

  @override
  String get periodAll => 'Всё';

  @override
  String get sourceAll => 'Все источники';

  @override
  String get sourceLive => 'Live';

  @override
  String get sourceHistory => 'Память датчика';

  @override
  String get noMeasurements => 'Нет измерений за период.';

  @override
  String recordsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n записи',
      many: '$n записей',
      few: '$n записи',
      one: '$n запись',
      zero: 'нет записей',
    );
    return '$_temp0';
  }

  @override
  String get downloadHistory => 'Загрузить из датчика';

  @override
  String get downloadNeedsConnection =>
      'Подключите датчик, чтобы загрузить его память.';

  @override
  String get cancel => 'Отмена';

  @override
  String historyRunning(int blocks, int received) {
    return 'Загрузка: блок $blocks, получено $received';
  }

  @override
  String historyComplete(int received, int added) {
    return 'Загрузка завершена: получено $received, новых $added';
  }

  @override
  String historyIncomplete(String reason, int received, int added) {
    return 'Загрузка не завершена ($reason): получено $received, сохранено новых $added';
  }

  @override
  String get reasonCancelled => 'отменена';

  @override
  String get reasonTimeout => 'датчик не ответил';

  @override
  String get reasonFailed => 'ошибка';

  @override
  String get reasonDisconnected => 'соединение потеряно';

  @override
  String get historyDatesNote =>
      'Без синхронизации часы датчика начинают с 2021-01-01. Если в журнале есть момент синхронизации, более ранние даты пересчитываются приблизительно; иначе остаются такими, как их записал датчик.';

  @override
  String get exportCsv => 'Экспорт CSV';

  @override
  String get exportEmpty => 'Нечего экспортировать.';

  @override
  String get zoomIn => 'Увеличить';

  @override
  String get zoomOut => 'Уменьшить';

  @override
  String get zoomReset => 'Весь период';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get language => 'Язык';

  @override
  String get languageSystem => 'Системный';

  @override
  String get pollInterval => 'Интервал опроса';

  @override
  String seconds(int n) {
    return '$n с';
  }

  @override
  String get sensorSettings => 'Настройки датчика';

  @override
  String get alarmSound => 'Звук тревоги';

  @override
  String get alarmSoundHint =>
      'Датчик пищит, когда CO₂ выше порога тревоги. Настройка хранится в самом датчике.';

  @override
  String get alarmSoundNeedsConnection =>
      'Подключите датчик, чтобы изменить настройку.';

  @override
  String get alarmSoundReading => 'Чтение из датчика…';

  @override
  String get alarmSoundUnknown => 'Датчик не сообщил состояние.';

  @override
  String get alarmSoundFailed => 'Датчик не подтвердил изменение.';

  @override
  String get deviceName => 'Имя датчика';

  @override
  String get deviceNameHint => 'Показывается вместо Bluetooth-имени';

  @override
  String get forgetDevice => 'Забыть датчик';

  @override
  String get save => 'Сохранить';

  @override
  String get localData => 'Локальные данные';

  @override
  String localDataCounts(int live, int history) {
    return 'Live: $live, из памяти датчика: $history';
  }

  @override
  String get deleteAllData => 'Удалить все измерения';

  @override
  String get deleteConfirmTitle => 'Удалить все измерения?';

  @override
  String get deleteConfirmBody =>
      'Все сохранённые измерения будут удалены с устройства. Это нельзя отменить.';

  @override
  String get delete => 'Удалить';

  @override
  String get diagnostics => 'Диагностика';

  @override
  String get rawPackets => 'Записывать сырые пакеты';

  @override
  String get rawPacketsHint => 'Применяется со следующего подключения';

  @override
  String get clear => 'Очистить';

  @override
  String get emptyLog => 'Журнал пуст';

  @override
  String get about => 'О приложении';

  @override
  String get aboutBody =>
      'Неофициальный локальный клиент для Honeywell HTRAM-V1-W. Протокол получен обратной разработкой; поведение конкретной прошивки не гарантируется.';

  @override
  String historyRestored(int n) {
    return 'Даты $n записей, сделанных до синхронизации часов, пересчитаны по скачку часов (точность около ±1 мин).';
  }

  @override
  String emptyPeriodLatest(String date) {
    return 'Нет измерений за период. Последняя запись: $date.';
  }

  @override
  String get showAll => 'Показать всё';

  @override
  String get restoredMark => 'дата восстановлена';

  @override
  String get humComfort => 'Комфортно';

  @override
  String get humDry => 'Сухо';

  @override
  String get humVeryDry => 'Очень сухо';

  @override
  String get humHumid => 'Влажно';

  @override
  String get humVeryHumid => 'Очень влажно';
}
