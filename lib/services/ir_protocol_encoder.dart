
import '../models/ir_command.dart';
import '../models/ir_signal.dart';

class IrProtocolEncoder {
  /// Converts an IRDB command into a timed IR signal.
  ///
  /// Supported protocols:
  /// - NEC: standard or extended 32-bit address/command frame.
  /// - Samsung20: 6-bit device + 6-bit subdevice + 8-bit function.
  IrSignal encode(IrCommand command) {
    final protocol = command.protocol
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');

    switch (protocol) {
      case 'NEC':
        return _encodeNec(command);

      case 'SAMSUNG20':
        return _encodeSamsung20(command);

      default:
        throw UnsupportedError(
          'Unsupported IR protocol: ${command.protocol}',
        );
    }
  }

  IrSignal _encodeNec(IrCommand command) {
    final device = _parseField(command.device, 'device', 0xFF);
    final rawSubdevice = int.tryParse(command.subdevice.trim());

    if (rawSubdevice == null || rawSubdevice < -1 || rawSubdevice > 0xFF) {
      throw FormatException(
        'Invalid NEC subdevice value: "${command.subdevice}".',
      );
    }

    // IRDB uses -1 to represent the standard NEC inverse address byte.
    final subdevice =
        rawSubdevice == -1 ? device ^ 0xFF : rawSubdevice;

    final function = _parseField(command.function, 'function', 0xFF);

    final pattern = <int>[
      9000,
      4500,
    ];

    // NEC fields are transmitted in this order, each LSB-first.
    _appendBits(pattern, device, 8);
    _appendBits(pattern, subdevice, 8);
    _appendBits(pattern, function, 8);
    _appendBits(pattern, function ^ 0xFF, 8);

    pattern.add(560);

    return IrSignal(
      frequency: 38000,
      pattern: pattern,
    );
  }

  IrSignal _encodeSamsung20(IrCommand command) {
    final device = _parseField(command.device, 'device', 0x3F);

    final rawSubdevice = int.tryParse(command.subdevice.trim());

    if (rawSubdevice == null || rawSubdevice < -1 || rawSubdevice > 0x3F) {
      throw FormatException(
        'Invalid Samsung20 subdevice value: "${command.subdevice}".',
      );
    }

    // IRDB uses -1 to represent an absent subdevice.
    final subdevice = rawSubdevice == -1 ? 0 : rawSubdevice;

    final function = _parseField(command.function, 'function', 0xFF);

    final data = (function << 12) | (subdevice << 6) | device;

    const unit = 564;

    final pattern = <int>[
      unit * 8,
      unit * 8,
    ];

    _appendBits(
      pattern,
      data,
      20,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );

    pattern.add(unit);

    return IrSignal(
      frequency: 38400,
      pattern: pattern,
    );
  }


  void _appendBits(
    List<int> pattern,
    int value,
    int bitCount, {
    int markDuration = 560,
    int zeroSpace = 560,
    int oneSpace = 1690,
  }) {
    for (var bit = 0; bit < bitCount; bit++) {
      final isOne = ((value >> bit) & 1) == 1;

      pattern
        ..add(markDuration)
        ..add(isOne ? oneSpace : zeroSpace);
    }
  }

  int _parseField(String value, String fieldName, int maximum) {
    final parsed = int.tryParse(value.trim());

    if (parsed == null) {
      throw FormatException(
        'Invalid $fieldName value: "$value". Expected an integer.',
      );
    }

    if (parsed < 0 || parsed > maximum) {
      throw RangeError(
        '$fieldName must be between 0 and $maximum, got $parsed.',
      );
    }

    return parsed;
  }
}
