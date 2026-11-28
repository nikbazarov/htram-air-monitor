import 'dart:typed_data';

import 'crc16.dart';

/// Кадр протокола HTRAM:
/// `7B <addr> <len:uint16 BE> <cmd:2> <body…> <crc:uint16 BE> 7D`.
///
/// CRC считается от `7B` до конца body. В справочных реализациях `len` равен
/// числу байт после поля длины (cmd + body + crc + end). В README встречается
/// пример инициализации, где `len` равен полной длине кадра, поэтому
/// [FrameAssembler] принимает оба варианта, если совпадают маркер конца и CRC.
class Frame {
  Frame({required this.command, required List<int> body, this.address = 0x41})
    : body = Uint8List.fromList(body);

  static const int start = 0x7B;
  static const int end = 0x7D;

  /// Служебные байты: start, addr, len(2), cmd(2), crc(2), end.
  static const int overhead = 9;

  final int address;

  /// Код команды/ответа, два байта как uint16 BE, например `0x4144`.
  final int command;
  final Uint8List body;

  Uint8List encode() {
    final len = 2 + body.length + 3;
    final pre = <int>[
      start,
      address,
      (len >> 8) & 0xFF,
      len & 0xFF,
      (command >> 8) & 0xFF,
      command & 0xFF,
      ...body,
    ];
    final crc = crc16(pre);
    return Uint8List.fromList([...pre, crc >> 8, crc & 0xFF, end]);
  }

  @override
  String toString() =>
      'Frame(cmd=${command.toRadixString(16).padLeft(4, '0')}, '
      'body=${body.length}B)';
}

/// Собирает кадры из потока BLE-уведомлений: учитывает фрагментацию,
/// несколько кадров в одном уведомлении, мусор между кадрами, проверяет
/// длину, маркер конца и CRC. Буфер ограничен [maxBuffer].
class FrameAssembler {
  FrameAssembler({this.maxBuffer = 4096, this.maxFrame = 1024});

  final int maxBuffer;
  final int maxFrame;
  final List<int> _buf = [];

  int droppedBytes = 0;
  int crcErrors = 0;

  /// Какой вариант CRC совпал у последнего принятого кадра (для диагностики).
  Crc16Variant? lastCrcVariant;

  List<Frame> add(List<int> chunk) {
    _buf.addAll(chunk);
    if (_buf.length > maxBuffer) {
      final drop = _buf.length - maxBuffer;
      _buf.removeRange(0, drop);
      droppedBytes += drop;
    }
    final out = <Frame>[];
    while (true) {
      final startIdx = _buf.indexOf(Frame.start);
      if (startIdx < 0) {
        droppedBytes += _buf.length;
        _buf.clear();
        break;
      }
      if (startIdx > 0) {
        _buf.removeRange(0, startIdx);
        droppedBytes += startIdx;
      }
      if (_buf.length < 4) break;
      final len = (_buf[2] << 8) | _buf[3];
      final candidates = <int>{
        len + 4,
        len,
      }.where((t) => t >= Frame.overhead && t <= maxFrame).toList()..sort();
      if (candidates.isEmpty) {
        _skipStart();
        continue;
      }
      // Ждём, пока хватит байт для самого длинного варианта, если
      // короткий вариант не подошёл.
      Frame? frame;
      var needMore = false;
      for (final total in candidates) {
        if (_buf.length < total) {
          needMore = true;
          break;
        }
        frame = _tryParse(total);
        if (frame != null) {
          _buf.removeRange(0, total);
          break;
        }
      }
      if (frame != null) {
        out.add(frame);
        continue;
      }
      if (needMore) break;
      _skipStart();
    }
    return out;
  }

  void reset() => _buf.clear();

  void _skipStart() {
    _buf.removeAt(0);
    droppedBytes++;
  }

  Frame? _tryParse(int total) {
    if (_buf[total - 1] != Frame.end) return null;
    final pre = _buf.sublist(0, total - 3);
    final got = (_buf[total - 3] << 8) | _buf[total - 2];
    Crc16Variant? matched;
    for (final v in Crc16Variant.values) {
      if (crc16(pre, variant: v) == got) {
        matched = v;
        break;
      }
    }
    if (matched == null) {
      crcErrors++;
      return null;
    }
    lastCrcVariant = matched;
    return Frame(
      address: _buf[1],
      command: (_buf[4] << 8) | _buf[5],
      body: _buf.sublist(6, total - 3),
    );
  }
}
