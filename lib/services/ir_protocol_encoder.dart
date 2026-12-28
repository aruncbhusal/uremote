import '../models/ir_command.dart';
import '../models/ir_signal.dart';

class IrProtocolEncoder {
  // Last successfully transmitted toggle value, shared across encoder
  // instances for the lifetime of the app process.
  static final Map<String, int> _toggleStates = {};

  String _toggleKey(String protocol, IrCommand command) {
    return '$protocol:${command.device.trim()}:${command.subdevice.trim()}';
  }

  int _currentToggle(String protocol, IrCommand command) {
    return _toggleStates[_toggleKey(protocol, command)] ?? 0;
  }

  /// Records a toggle value only after the corresponding transmission succeeds.
  ///
  /// Call this only after IrTransmitter.transmit completes successfully.
  void commitSuccessfulTransmission(IrCommand command) {
    final protocol = _normalizeProtocol(command.protocol);

    if (protocol != 'RC5' && protocol != 'RC6') {
      return;
    }

    final key = _toggleKey(protocol, command);
    _toggleStates[key] = (_toggleStates[key] ?? 0) ^ 1;
  }

  static const Set<String> supportedProtocols = {
    'NEC',
    'NEC1',
    'SAMSUNG20',
    'SONY12',
    'SONY15',
    'JVC',
    'PANASONIC',
    'SAMSUNG',
    'APPLE',
    'AIWA',
    'RCA',
    'RC5',
    'RC6',
    'SHARP',
  };

  /// Returns whether this encoder can generate a one-shot frame for [protocol].
  static bool supportsProtocol(String protocol) {
    return supportedProtocols.contains(_normalizeProtocol(protocol));
  }

  /// Converts an IRDB command into a timed IR signal.
  ///
  /// NEC1 uses the same initial frame as NEC. Its special hold-repeat frame
  /// is not implemented; commands are sent as one-shot taps.
  ///
  /// Aiwa ditto repeats and JVC headerless repeats are also not implemented.
  /// Sony SIRC sends three complete frames at 45 ms start-to-start intervals.
  ///
  /// Apple IRDB mapping: device/subdevice are the Apple D/S bytes;
  /// function is the 8-bit remote ID I. The 7-bit F field is zero.
  ///
  /// RC5 and RC6 maintain per-device toggle state across key presses.
  /// Held-key repeat sequences are not implemented.
  IrSignal encode(IrCommand command) {
    final protocol = _normalizeProtocol(command.protocol);

    switch (protocol) {
      case 'NEC':
      case 'NEC1':
        return _encodeNec(command);

      case 'SAMSUNG20':
        return _encodeSamsung20(command);

      case 'SONY12':
        return _encodeSony(command, addressBits: 5);

      case 'SONY15':
        return _encodeSony(command, addressBits: 8);

      case 'JVC':
        return _encodeJvc(command);

      case 'PANASONIC':
        return _encodePanasonic(command);

      case 'SAMSUNG':
        return _encodeSamsung(command);

      case 'APPLE':
        return _encodeApple(command);

      case 'AIWA':
        return _encodeAiwa(command);

      case 'RCA':
        return _encodeRca(command);

      case 'RC5':
        return _encodeRc5(command);

      case 'RC6':
        return _encodeRc6(command);

      case 'SHARP':
        return _encodeSharp(command);

      default:
        throw UnsupportedError(
          'Unsupported IR protocol: ${command.protocol}',
        );
    }
  }

  static String _normalizeProtocol(String protocol) {
    return protocol.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  IrSignal _encodeNec(IrCommand command) {
    final device = _parseField(command.device, 'device', 0xFF);
    final rawSubdevice = _parseSubdevice(command.subdevice, 'NEC', 0xFF);

    // IRDB uses -1 to represent the standard NEC inverse address byte.
    final subdevice = rawSubdevice == -1 ? device ^ 0xFF : rawSubdevice;

    final function = _parseField(command.function, 'function', 0xFF);

    final pattern = <int>[9000, 4500];

    _appendBits(pattern, device, 8);
    _appendBits(pattern, subdevice, 8);
    _appendBits(pattern, function, 8);
    _appendBits(pattern, function ^ 0xFF, 8);

    pattern.add(560);

    return IrSignal(frequency: 38000, pattern: pattern);
  }

  IrSignal _encodeSamsung20(IrCommand command) {
    final device = _parseField(command.device, 'device', 0x3F);
    final rawSubdevice = _parseSubdevice(
      command.subdevice,
      'Samsung20',
      0x3F,
    );

    // IRDB uses -1 to represent an absent subdevice.
    final subdevice = rawSubdevice == -1 ? 0 : rawSubdevice;
    final function = _parseField(command.function, 'function', 0xFF);
    final data = (function << 12) | (subdevice << 6) | device;

    const unit = 564;
    final pattern = <int>[unit * 8, unit * 8];

    _appendBits(
      pattern,
      data,
      20,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );

    pattern.add(unit);

    return IrSignal(frequency: 38400, pattern: pattern);
  }

  IrSignal _encodeSony(
    IrCommand command, {
    required int addressBits,
  }) {
    final addressMaximum = (1 << addressBits) - 1;
    final address = _parseField(
      command.device,
      'Sony address',
      addressMaximum,
    );
    final function = _parseField(command.function, 'Sony function', 0x7F);
    _requireNoSubdevice(command.subdevice, 'Sony SIRC');

    // SIRC transmits command first, then address, both LSB-first.
    final data = (address << 7) | function;
    final bitCount = 7 + addressBits;

    const frequency = 40000;
    const unit = 600;
    const frameInterval = 45000;

    final pattern = <int>[];

    for (var frame = 0; frame < 3; frame++) {
      pattern
        ..add(unit * 4) // Start mark.
        ..add(unit); // Start space.

      var frameDuration = unit * 5;

      for (var bit = 0; bit < bitCount; bit++) {
        final isOne = ((data >> bit) & 1) == 1;
        final mark = isOne ? unit * 2 : unit;

        pattern.add(mark);
        frameDuration += mark + unit;

        // The final bit's space is represented by the inter-frame gap.
        if (bit < bitCount - 1) {
          pattern.add(unit);
        }
      }

      if (frame < 2) {
        // Account for the omitted final 600 us bit space so that the
        // next frame's leading mark starts exactly 45 ms after this one.
        pattern.add(frameInterval - frameDuration + unit);
      }
    }

    return IrSignal(frequency: frequency, pattern: pattern);
  }

  IrSignal _encodeJvc(IrCommand command) {
    final device = _parseField(command.device, 'JVC address', 0xFF);
    final function = _parseField(command.function, 'JVC function', 0xFF);
    _requireNoSubdevice(command.subdevice, 'JVC');

    const unit = 526;
    final pattern = <int>[
      8400,
      4200,
    ];

    _appendBits(
      pattern,
      device,
      8,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );
    _appendBits(
      pattern,
      function,
      8,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );

    pattern.add(unit);

    return IrSignal(frequency: 38000, pattern: pattern);
  }

  IrSignal _encodePanasonic(IrCommand command) {
    final device = _parseField(command.device, 'Panasonic device', 0xFF);
    final subdevice = _parseField(
      command.subdevice,
      'Panasonic subdevice',
      0xFF,
    );
    final function = _parseField(
      command.function,
      'Panasonic function',
      0xFF,
    );

    final checksum = device ^ subdevice ^ function;

    const unit = 432;
    final pattern = <int>[
      unit * 8,
      unit * 4,
    ];

    // Panasonic 48-bit frame:
    // OEM1=2, OEM2=32, D, S, F, XOR checksum. Bytes are LSB-first.
    for (final byte in [2, 32, device, subdevice, function, checksum]) {
      _appendBits(
        pattern,
        byte,
        8,
        markDuration: unit,
        zeroSpace: unit,
        oneSpace: unit * 3,
      );
    }

    pattern.add(unit);

    return IrSignal(frequency: 37000, pattern: pattern);
  }

  IrSignal _encodeSamsung(IrCommand command) {
    final device = _parseField(command.device, 'Samsung device', 0xFF);
    final subdevice = _parseField(
      command.subdevice,
      'Samsung subdevice',
      0xFF,
    );
    final function = _parseField(
      command.function,
      'Samsung function',
      0xFF,
    );

    const unit = 560;
    final pattern = <int>[
      unit * 8,
      unit * 8,
    ];

    // Standard Samsung32: D, S, F, inverse F. LSB-first.
    _appendBits(pattern, device, 8);
    _appendBits(pattern, subdevice, 8);
    _appendBits(pattern, function, 8);
    _appendBits(pattern, function ^ 0xFF, 8);

    pattern.add(unit);

    return IrSignal(frequency: 38000, pattern: pattern);
  }

  IrSignal _encodeApple(IrCommand command) {
    final device = _parseField(command.device, 'Apple device', 0xFF);
    final subdevice = _parseField(
      command.subdevice,
      'Apple subdevice',
      0xFF,
    );
    final remoteId = _parseField(
      command.function,
      'Apple remote ID',
      0xFF,
    );

    // Standard Apple remote layout:
    // D:8, S:8, C:1, F:7, I:8.
    // This IRDB mapping uses F=0 and stores I in the function column.
    const functionField = 0;
    final parity =
        (_countSetBits(functionField) + _countSetBits(remoteId)) % 2 == 0
            ? 1
            : 0;

    const unit = 564;
    final pattern = <int>[
      unit * 16,
      unit * 8,
    ];

    _appendBits(
      pattern,
      device,
      8,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );
    _appendBits(
      pattern,
      subdevice,
      8,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );
    _appendBits(
      pattern,
      parity,
      1,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );
    _appendBits(
      pattern,
      functionField,
      7,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );
    _appendBits(
      pattern,
      remoteId,
      8,
      markDuration: unit,
      zeroSpace: unit,
      oneSpace: unit * 3,
    );

    pattern.add(unit);

    return IrSignal(frequency: 38400, pattern: pattern);
  }

  IrSignal _encodeAiwa(IrCommand command) {
    final device = _parseField(command.device, 'Aiwa device', 0xFF);
    final subdevice = _parseField(
      command.subdevice,
      'Aiwa subdevice',
      0x1F,
    );
    final function = _parseField(command.function, 'Aiwa function', 0xFF);

    const unit = 550;
    final pattern = <int>[
      unit * 16,
      unit * 8,
    ];

    // Aiwa: D:8, S:5, ~D:8, ~S:5, F:8, ~F:8. LSB-first.
    _appendBits(pattern, device, 8,
        markDuration: unit, zeroSpace: unit, oneSpace: unit * 3);
    _appendBits(pattern, subdevice, 5,
        markDuration: unit, zeroSpace: unit, oneSpace: unit * 3);
    _appendBits(pattern, device ^ 0xFF, 8,
        markDuration: unit, zeroSpace: unit, oneSpace: unit * 3);
    _appendBits(pattern, subdevice ^ 0x1F, 5,
        markDuration: unit, zeroSpace: unit, oneSpace: unit * 3);
    _appendBits(pattern, function, 8,
        markDuration: unit, zeroSpace: unit, oneSpace: unit * 3);
    _appendBits(pattern, function ^ 0xFF, 8,
        markDuration: unit, zeroSpace: unit, oneSpace: unit * 3);

    pattern.add(unit);

    return IrSignal(frequency: 38000, pattern: pattern);
  }

  IrSignal _encodeRca(IrCommand command) {
    final device = _parseField(command.device, 'RCA device', 0x0F);
    final function = _parseField(command.function, 'RCA function', 0xFF);
    _requireNoSubdevice(command.subdevice, 'RCA');

    const unit = 460;
    final pattern = <int>[
      unit * 8,
      unit * 8,
    ];

    // RCA is MSB-first: D:4, F:8, ~D:4, ~F:8.
    _appendBits(
      pattern,
      device,
      4,
      lsbFirst: false,
      markDuration: unit,
      zeroSpace: unit * 2,
      oneSpace: unit * 4,
    );
    _appendBits(
      pattern,
      function,
      8,
      lsbFirst: false,
      markDuration: unit,
      zeroSpace: unit * 2,
      oneSpace: unit * 4,
    );
    _appendBits(
      pattern,
      device ^ 0x0F,
      4,
      lsbFirst: false,
      markDuration: unit,
      zeroSpace: unit * 2,
      oneSpace: unit * 4,
    );
    _appendBits(
      pattern,
      function ^ 0xFF,
      8,
      lsbFirst: false,
      markDuration: unit,
      zeroSpace: unit * 2,
      oneSpace: unit * 4,
    );

    pattern.add(unit);

    return IrSignal(frequency: 58000, pattern: pattern);
  }

  IrSignal _encodeRc5(IrCommand command) {
    final address = _parseField(command.device, 'RC5 address', 0x1F);
    final commandValue = _parseField(
      command.function,
      'RC5 command',
      0x7F,
    );
    _requireNoSubdevice(command.subdevice, 'RC5');

    const unit = 889;
    final toggle = _currentToggle('RC5', command);

    // Standard RC5 uses S1=1. S2 is the field bit:
    // 1 for commands 0-63, 0 for extended commands 64-127.
    final fieldBit = commandValue < 0x40 ? 1 : 0;
    final commandBits = commandValue & 0x3F;

    final bits = <int>[
      1,
      fieldBit,
      toggle,
    ];

    for (var bit = 4; bit >= 0; bit--) {
      bits.add((address >> bit) & 1);
    }

    for (var bit = 5; bit >= 0; bit--) {
      bits.add((commandBits >> bit) & 1);
    }

    // RC5 Manchester encoding:
    // 0 = mark, space; 1 = space, mark.
    final halfBits = <bool>[];

    for (final bit in bits) {
      if (bit == 1) {
        halfBits
          ..add(false)
          ..add(true);
      } else {
        halfBits
          ..add(true)
          ..add(false);
      }
    }

    // The first start bit begins with an idle half-bit. ConsumerIrManager
    // patterns must start with a mark, so omit that leading idle interval.
    while (halfBits.isNotEmpty && !halfBits.first) {
      halfBits.removeAt(0);
    }

    // The final idle interval is an implicit trailing gap.
    while (halfBits.isNotEmpty && !halfBits.last) {
      halfBits.removeLast();
    }

    final pattern = <int>[];

    for (final isMark in halfBits) {
      _appendLevel(pattern, isMark, unit);
    }

    return IrSignal(frequency: 36000, pattern: pattern);
  }

  IrSignal _encodeRc6(IrCommand command) {
    final address = _parseField(command.device, 'RC6 address', 0xFF);
    final function = _parseField(command.function, 'RC6 function', 0xFF);
    _requireNoSubdevice(command.subdevice, 'RC6');

    const unit = 444;
    final toggle = _currentToggle('RC6', command);

    // RC6 Mode 0 leader: 6T mark followed by 2T space.
    final pattern = <int>[
      unit * 6,
      unit * 2,
    ];

    // Header: start bit 1, followed by Mode 000.
    for (final bit in [1, 0, 0, 0]) {
      _appendManchesterBit(pattern, bit, unit);
    }

    // RC6 toggle symbol has double-width halves (2T each).
    // Toggle 0 = space then mark; toggle 1 = mark then space.
    if (toggle == 1) {
      _appendLevel(pattern, true, unit * 2);
      _appendLevel(pattern, false, unit * 2);
    } else {
      _appendLevel(pattern, false, unit * 2);
      _appendLevel(pattern, true, unit * 2);
    }

    // Address and command are both transmitted MSB-first.
    for (var bit = 7; bit >= 0; bit--) {
      _appendManchesterBit(pattern, (address >> bit) & 1, unit);
    }

    for (var bit = 7; bit >= 0; bit--) {
      _appendManchesterBit(pattern, (function >> bit) & 1, unit);
    }

    // The trailing signal-free interval is implicit. Remove the final
    // space if the last data bit ended with one.
    if (pattern.length.isEven) {
      pattern.removeLast();
    }

    return IrSignal(frequency: 36000, pattern: pattern);
  }

  IrSignal _encodeSharp(IrCommand command) {
    final device = _parseField(command.device, 'Sharp address', 0x1F);
    final function = _parseField(command.function, 'Sharp function', 0xFF);
    _requireNoSubdevice(command.subdevice, 'Sharp');

    const unit = 264;
    final pattern = <int>[];

    // Sharp sends two halves:
    // D:5, F:8, 1:2, stop mark, gap
    // D:5, ~F:8, 2:2, stop mark, gap
    //
    // Data fields are transmitted LSB-first.
    _appendSharpHalf(
      pattern,
      device: device,
      function: function,
      constant: 1,
      unit: unit,
      includeGap: true,
    );

    _appendSharpHalf(
      pattern,
      device: device,
      function: function ^ 0xFF,
      constant: 2,
      unit: unit,
      includeGap: false,
    );

    return IrSignal(frequency: 38000, pattern: pattern);
  }

  void _appendSharpHalf(
    List<int> pattern, {
    required int device,
    required int function,
    required int constant,
    required int unit,
    required bool includeGap,
  }) {
    _appendBits(
      pattern,
      device,
      5,
      markDuration: unit,
      zeroSpace: unit * 3,
      oneSpace: unit * 7,
    );

    _appendBits(
      pattern,
      function,
      8,
      markDuration: unit,
      zeroSpace: unit * 3,
      oneSpace: unit * 7,
    );

    // The fixed two-bit field is 01 in the first half and 10 in the second.
    _appendBits(
      pattern,
      constant,
      2,
      markDuration: unit,
      zeroSpace: unit * 3,
      oneSpace: unit * 7,
    );

    // Stop mark.
    pattern.add(unit);

    if (includeGap) {
      pattern.add(unit * 165);
    }
  }

  void _appendManchesterBit(
    List<int> pattern,
    int bit,
    int unit,
  ) {
    if (bit == 1) {
      _appendLevel(pattern, true, unit);
      _appendLevel(pattern, false, unit);
    } else {
      _appendLevel(pattern, false, unit);
      _appendLevel(pattern, true, unit);
    }
  }

  void _appendLevel(
    List<int> pattern,
    bool isMark,
    int duration,
  ) {
    if (pattern.isEmpty) {
      if (!isMark) {
        throw StateError('IR signal cannot begin with a space.');
      }

      pattern.add(duration);
      return;
    }

    // An odd-length pattern ends with a mark; an even-length one ends
    // with a space. Merge adjacent intervals of the same level.
    final lastIsMark = pattern.length.isOdd;

    if (lastIsMark == isMark) {
      pattern[pattern.length - 1] += duration;
    } else {
      pattern.add(duration);
    }
  }

  void _appendBits(
    List<int> pattern,
    int value,
    int bitCount, {
    bool lsbFirst = true,
    int markDuration = 560,
    int zeroSpace = 560,
    int oneSpace = 1690,
  }) {
    for (var bit = 0; bit < bitCount; bit++) {
      final bitIndex = lsbFirst ? bit : bitCount - bit - 1;
      final isOne = ((value >> bitIndex) & 1) == 1;

      pattern
        ..add(markDuration)
        ..add(isOne ? oneSpace : zeroSpace);
    }
  }

  int _parseSubdevice(String value, String protocol, int maximum) {
    final parsed = int.tryParse(value.trim());

    if (parsed == null || parsed < -1 || parsed > maximum) {
      throw FormatException(
        'Invalid $protocol subdevice value: "$value".',
      );
    }

    return parsed;
  }

  void _requireNoSubdevice(String value, String protocol) {
    final parsed = int.tryParse(value.trim());

    if (parsed != -1) {
      throw FormatException(
        '$protocol does not define a subdevice; expected -1, got "$value".',
      );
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

  int _countSetBits(int value) {
    var count = 0;
    var remaining = value;

    while (remaining != 0) {
      count += remaining & 1;
      remaining >>= 1;
    }

    return count;
  }
}
