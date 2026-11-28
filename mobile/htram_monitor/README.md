# HTRAM Monitor — Flutter / Android

Локальное Android-приложение для Honeywell HTRAM-V1-W. Bluetooth используется на телефоне; компьютеру Bluetooth не нужен. Постановка: [SPEC.md](SPEC.md).

## Состояние

Подготовлены постановка, структура и стартовый экран Flutter. BLE и хранение ещё не реализованы. Android-обвязка ещё не сгенерирована: при подготовке Flutter SDK отсутствовал в PATH. APK не собирался, подключение к датчику не проверялось.

## Подготовка и запуск

Установить Flutter stable и Android SDK по https://docs.flutter.dev/platform-integration/android/setup. Затем из этой папки:

```powershell
flutter doctor
flutter create --platforms=android --project-name htram_monitor .
flutter pub get
flutter analyze
flutter devices
flutter run -d <device-id>
```

Перед генерацией сохранить изменения в Git и проверить получившийся diff: SDK может добавить или обновить шаблонные файлы, включая пример теста. Для BLE-проверок подключить физический Android-телефон по USB с включённой отладкой. Стартовый экран не подключается к датчику и не показывает вымышленные измерения.

Предлагаемая BLE-зависимость: flutter_reactive_ble, BSD-3-Clause, https://pub.dev/packages/flutter_reactive_ble. Добавить и зафиксировать версию вместе с pubspec.lock на этапе реализации BLE. До этого runtime-зависимости ограничены Flutter SDK.

## Структура

- `lib/main.dart` — точка входа, стартовый экран.
- `lib/protocol/` — чистый Dart: пакеты, CRC, сборка фрагментов, декодирование.
- `lib/ble/` — Android BLE-транспорт и последовательная очередь GATT.
- `lib/data/` — модели, репозиторий, локальное хранилище.
- `lib/features/` — поиск, монитор, история, настройки.
- `test/` — протокольные тесты по сохранённым реальным пакетам.

Оригинальные Python/JS — справочные реализации с известными ошибками; не переносить парсеры буквально. `../../backup/backup_htram_v1.bin` не является зависимостью приложения и не должен попадать в assets или сборку.
