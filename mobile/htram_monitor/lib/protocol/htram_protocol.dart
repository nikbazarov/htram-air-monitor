/// Протокол Honeywell HTRAM-V1-W. Чистый Dart, без Flutter и BLE.
library;

export 'crc16.dart';
export 'frame.dart';
export 'messages.dart';

abstract final class HtramGatt {
  static const String service = 'fc247940-6e08-11e4-80fc-0002a5d5c51b';
  static const String write = '3d115840-6e0b-11e4-b24f-0002a5d5c51b';
  static const String notify = 'f833d6c0-6e0b-11e4-9136-0002a5d5c51b';
  static const String namePrefix = 'HTRAM';
}
