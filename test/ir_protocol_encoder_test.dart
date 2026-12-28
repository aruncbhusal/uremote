import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/models/ir_command.dart';
import 'package:uremote/services/ir_protocol_encoder.dart';

void main() {
  final encoder = IrProtocolEncoder();

  int decodeByte(List<int> pattern, int startIndex) {
    var value = 0;

    for (var bit = 0; bit < 8; bit++) {
      final space = pattern[startIndex + bit * 2 + 1];

      if (space == 1690) {
        value |= 1 << bit;
      }
    }

    return value;
  }

  int decodeProtocolBits(
    List<int> pattern,
    int startIndex,
    int bitCount, {
    required int zeroSpace,
    required int oneSpace,
    bool lsbFirst = true,
  }) {
    var value = 0;

    for (var bit = 0; bit < bitCount; bit++) {
      final space = pattern[startIndex + bit * 2 + 1];
      final decodedBit = space == oneSpace ? 1 : 0;
      final bitIndex = lsbFirst ? bit : bitCount - bit - 1;

      expect(
        space == zeroSpace || space == oneSpace,
        isTrue,
        reason: 'Unexpected bit space at bit $bit: $space',
      );

      value |= decodedBit << bitIndex;
    }

    return value;
  }

  List<bool> expandSignalLevels(List<int> pattern, int unit) {
    final levels = <bool>[];

    for (var i = 0; i < pattern.length; i++) {
      expect(
        pattern[i] % unit,
        0,
        reason: 'Duration ${pattern[i]} is not a multiple of $unit.',
      );

      levels.addAll(
        List<bool>.filled(
          pattern[i] ~/ unit,
          i.isEven,
        ),
      );
    }

    return levels;
  }

  int decodeManchesterBits(
    List<bool> levels,
    int startHalfBit,
    int bitCount, {
    bool markSpaceIsOne = false,
  }) {
    var value = 0;

    for (var bit = 0; bit < bitCount; bit++) {
      final first = levels[startHalfBit + bit * 2];
      final second = levels[startHalfBit + bit * 2 + 1];

      expect(first, isNot(second));

      final decodedBit = first == markSpaceIsOne ? 1 : 0;
      value = (value << 1) | decodedBit;
    }

    return value;
  }

  group('NEC encoding', () {
    test('encodes an extended NEC frame with correct byte order', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER_TOGGLE',
          protocol: 'NEC',
          device: '135',
          subdevice: '78',
          function: '23',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.length, 67);
      expect(signal.pattern.take(2).toList(), [9000, 4500]);

      expect(decodeByte(signal.pattern, 2), 135);
      expect(decodeByte(signal.pattern, 18), 78);
      expect(decodeByte(signal.pattern, 34), 23);
      expect(decodeByte(signal.pattern, 50), 232);

      expect(signal.pattern.last, 560);
    });

    test('encodes standard NEC using the inverse address byte', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER_ON',
          protocol: 'NEC',
          device: '4',
          subdevice: '-1',
          function: '196',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.length, 67);

      expect(decodeByte(signal.pattern, 2), 4);
      expect(decodeByte(signal.pattern, 18), 251);
      expect(decodeByte(signal.pattern, 34), 196);
      expect(decodeByte(signal.pattern, 50), 59);
    });

    test('rejects an invalid NEC subdevice', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'NEC',
            device: '4',
            subdevice: '-2',
            function: '196',
          ),
        ),
        throwsFormatException,
      );
    });
  });

  group('Samsung20 encoding', () {
    test('encodes a valid 20-bit frame', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Samsung20',
          device: '1',
          subdevice: '8',
          function: '39',
        ),
      );

      expect(signal.frequency, 38400);
      expect(signal.pattern.length, 43);
      expect(signal.pattern.take(2).toList(), [4512, 4512]);
      expect(signal.pattern.last, 564);
    });

    test('encodes device, subdevice and function LSB-first', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Samsung20',
          device: '1',
          subdevice: '8',
          function: '39',
        ),
      );

      final dataPattern = signal.pattern.sublist(2, 42);

      int decodeBits(int start, int count) {
        var value = 0;

        for (var bit = 0; bit < count; bit++) {
          if (dataPattern[start + bit * 2 + 1] == 1692) {
            value |= 1 << bit;
          }
        }

        return value;
      }

      expect(decodeBits(0, 6), 1);
      expect(decodeBits(12, 6), 8);
      expect(decodeBits(24, 8), 39);
    });

    test('treats a missing subdevice as zero', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Samsung20',
          device: '1',
          subdevice: '-1',
          function: '39',
        ),
      );

      final dataPattern = signal.pattern.sublist(2, 42);

      final decodedSubdevice = List.generate(
        6,
        (bit) => dataPattern[12 + bit * 2 + 1] == 1692 ? 1 : 0,
      ).asMap().entries.fold<int>(
            0,
            (value, entry) => value | (entry.value << entry.key),
          );

      expect(decodedSubdevice, 0);
    });

    test('rejects an out-of-range Samsung20 device', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'Samsung20',
            device: '64',
            subdevice: '8',
            function: '39',
          ),
        ),
        throwsRangeError,
      );
    });
  });

  group('NEC1 encoding', () {
    test('uses the NEC initial frame for one-shot commands', () {
      const command = IrCommand(
        functionName: 'POWER',
        protocol: 'NEC1',
        device: '4',
        subdevice: '-1',
        function: '196',
      );

      final nec = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'NEC',
          device: '4',
          subdevice: '-1',
          function: '196',
        ),
      );

      final nec1 = encoder.encode(command);

      expect(nec1.frequency, nec.frequency);
      expect(nec1.pattern, nec.pattern);
      expect(nec1.hasValidPattern, isTrue);
    });
  });

  group('Sony SIRC encoding', () {
    test('encodes Sony12 with command before 5-bit address', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Sony12',
          device: '7',
          subdevice: '-1',
          function: '53',
        ),
      );

      expect(signal.frequency, 40000);
      expect(signal.pattern.take(2).toList(), [2400, 600]);

      // SIRC sends the 7-bit command first, LSB-first.
      expect(signal.pattern[2], 1200); // Function bit 0 is 1.
      expect(signal.pattern[4], 600); // Function bit 1 is 0.

      // Three frames, each beginning 45 ms after the previous one.
      expect(signal.pattern[26], 2400);
      expect(signal.pattern[52], 2400);
      expect(signal.hasValidPattern, isTrue);
      expect(signal.duration, lessThan(2000000));
    });

    test('encodes Sony15 with an 8-bit address', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Sony15',
          device: '135',
          subdevice: '-1',
          function: '53',
        ),
      );

      expect(signal.frequency, 40000);
      expect(signal.pattern.take(2).toList(), [2400, 600]);

      // 15-bit frames: 2 header timings + 29 data timings.
      // Each of the first two frames also has an inter-frame gap.
      expect(signal.pattern[32], 2400);
      expect(signal.pattern[64], 2400);
      expect(signal.hasValidPattern, isTrue);
    });

    test('rejects an address outside the Sony12 range', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'Sony12',
            device: '32',
            subdevice: '-1',
            function: '1',
          ),
        ),
        throwsRangeError,
      );
    });

    test('rejects a command outside the 7-bit SIRC range', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'Sony15',
            device: '1',
            subdevice: '-1',
            function: '128',
          ),
        ),
        throwsRangeError,
      );
    });
  });

  group('JVC encoding', () {
    test('encodes address and command LSB-first', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'JVC',
          device: '135',
          subdevice: '-1',
          function: '42',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.take(2).toList(), [8400, 4200]);
      expect(signal.pattern.length, 35);

      expect(
        decodeProtocolBits(
          signal.pattern,
          2,
          8,
          zeroSpace: 526,
          oneSpace: 1578,
        ),
        135,
      );
      expect(
        decodeProtocolBits(
          signal.pattern,
          18,
          8,
          zeroSpace: 526,
          oneSpace: 1578,
        ),
        42,
      );

      expect(signal.pattern.last, 526);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('Panasonic encoding', () {
    test('encodes the 48-bit frame with OEM bytes and checksum', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Panasonic',
          device: '135',
          subdevice: '78',
          function: '23',
        ),
      );

      expect(signal.frequency, 37000);
      expect(signal.pattern.take(2).toList(), [3456, 1728]);
      expect(signal.pattern.length, 99);

      final bytes = List.generate(
        6,
        (index) => decodeProtocolBits(
          signal.pattern,
          2 + index * 16,
          8,
          zeroSpace: 432,
          oneSpace: 1296,
        ),
      );

      expect(bytes, [2, 32, 135, 78, 23, 135 ^ 78 ^ 23]);
      expect(signal.pattern.last, 432);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('Samsung encoding', () {
    test('encodes the 32-bit address and command frame', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Samsung',
          device: '7',
          subdevice: '7',
          function: '42',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.take(2).toList(), [4480, 4480]);
      expect(signal.pattern.length, 67);

      final bytes = List.generate(
        4,
        (index) => decodeProtocolBits(
          signal.pattern,
          2 + index * 16,
          8,
          zeroSpace: 560,
          oneSpace: 1690,
        ),
      );

      expect(bytes, [7, 7, 42, 42 ^ 0xFF]);
      expect(signal.pattern.last, 560);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('Apple encoding', () {
    test('encodes D, S, parity, F and remote ID fields', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'KEY_MENU',
          protocol: 'Apple',
          device: '238',
          subdevice: '135',
          function: '1',
        ),
      );

      expect(signal.frequency, 38400);
      expect(signal.pattern.take(2).toList(), [9024, 4512]);
      expect(signal.pattern.length, 67);

      expect(
        decodeProtocolBits(
          signal.pattern,
          2,
          8,
          zeroSpace: 564,
          oneSpace: 1692,
        ),
        238,
      );
      expect(
        decodeProtocolBits(
          signal.pattern,
          18,
          8,
          zeroSpace: 564,
          oneSpace: 1692,
        ),
        135,
      );

      // F=0 and I=1 have an odd number of set bits, so C=0.
      expect(signal.pattern[34], 564);
      expect(signal.pattern[35], 564);

      expect(
        decodeProtocolBits(
          signal.pattern,
          50,
          8,
          zeroSpace: 564,
          oneSpace: 1692,
        ),
        1,
      );

      expect(signal.pattern.last, 564);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('Aiwa encoding', () {
    test('encodes the 42-bit frame with complemented fields', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Aiwa',
          device: '25',
          subdevice: '1',
          function: '42',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.take(2).toList(), [8800, 4400]);
      expect(signal.pattern.length, 87);

      final fields = [
        decodeProtocolBits(
          signal.pattern,
          2,
          8,
          zeroSpace: 550,
          oneSpace: 1650,
        ),
        decodeProtocolBits(
          signal.pattern,
          18,
          5,
          zeroSpace: 550,
          oneSpace: 1650,
        ),
        decodeProtocolBits(
          signal.pattern,
          28,
          8,
          zeroSpace: 550,
          oneSpace: 1650,
        ),
        decodeProtocolBits(
          signal.pattern,
          44,
          5,
          zeroSpace: 550,
          oneSpace: 1650,
        ),
        decodeProtocolBits(
          signal.pattern,
          54,
          8,
          zeroSpace: 550,
          oneSpace: 1650,
        ),
        decodeProtocolBits(
          signal.pattern,
          70,
          8,
          zeroSpace: 550,
          oneSpace: 1650,
        ),
      ];

      expect(fields, [25, 1, 25 ^ 0xFF, 1 ^ 0x1F, 42, 42 ^ 0xFF]);
      expect(signal.pattern.last, 550);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('RCA encoding', () {
    test('encodes the 24-bit frame MSB-first at 58 kHz', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'RCA',
          device: '15',
          subdevice: '-1',
          function: '42',
        ),
      );

      expect(signal.frequency, 58000);
      expect(signal.pattern.take(2).toList(), [3680, 3680]);
      expect(signal.pattern.length, 51);

      final fields = [
        decodeProtocolBits(
          signal.pattern,
          2,
          4,
          zeroSpace: 920,
          oneSpace: 1840,
          lsbFirst: false,
        ),
        decodeProtocolBits(
          signal.pattern,
          10,
          8,
          zeroSpace: 920,
          oneSpace: 1840,
          lsbFirst: false,
        ),
        decodeProtocolBits(
          signal.pattern,
          26,
          4,
          zeroSpace: 920,
          oneSpace: 1840,
          lsbFirst: false,
        ),
        decodeProtocolBits(
          signal.pattern,
          34,
          8,
          zeroSpace: 920,
          oneSpace: 1840,
          lsbFirst: false,
        ),
      ];

      expect(fields, [15, 42, 0, 42 ^ 0xFF]);
      expect(signal.pattern.last, 460);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('RC5 encoding', () {
    test('encodes address, command and initial toggle correctly', () {
      final rc5Encoder = IrProtocolEncoder();

      final signal = rc5Encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'RC5',
          device: '31',
          subdevice: '-1',
          function: '12',
        ),
      );

      expect(signal.frequency, 36000);
      expect(signal.hasValidPattern, isTrue);
      expect(signal.duration, lessThan(2000000));

      final levels = [
        false,
        ...expandSignalLevels(signal.pattern, 889),
      ];

      if (levels.length.isOdd) {
        levels.add(false);
      }

      expect(levels.length, 28);

      expect(decodeManchesterBits(levels, 0, 1), 1);
      expect(decodeManchesterBits(levels, 2, 1), 1);
      expect(decodeManchesterBits(levels, 4, 1), 0);
      expect(decodeManchesterBits(levels, 6, 5), 31);
      expect(decodeManchesterBits(levels, 16, 6), 12);
    });

    test('toggles after successful transmission is committed', () {
      final rc5Encoder = IrProtocolEncoder();

      const command = IrCommand(
        functionName: 'POWER',
        protocol: 'RC5',
        device: '30',
        subdevice: '-1',
        function: '12',
      );

      final first = rc5Encoder.encode(command);
      final repeatedBeforeCommit = rc5Encoder.encode(command);

      final firstLevels = [
        false,
        ...expandSignalLevels(first.pattern, 889),
      ];
      final repeatedLevels = [
        false,
        ...expandSignalLevels(repeatedBeforeCommit.pattern, 889),
      ];

      // Encoding alone must not advance the toggle.
      expect(decodeManchesterBits(firstLevels, 4, 1), 0);
      expect(decodeManchesterBits(repeatedLevels, 4, 1), 0);

      rc5Encoder.commitSuccessfulTransmission(command);

      final second = rc5Encoder.encode(command);
      final secondLevels = [
        false,
        ...expandSignalLevels(second.pattern, 889),
      ];

      expect(decodeManchesterBits(secondLevels, 4, 1), 1);
    });

    test('rejects an address outside the five-bit range', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'RC5',
            device: '32',
            subdevice: '-1',
            function: '1',
          ),
        ),
        throwsRangeError,
      );
    });

    test('shares toggle state across commands on the same device', () {
      final rc5Encoder = IrProtocolEncoder();

      final first = rc5Encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'RC5',
          device: '29',
          subdevice: '-1',
          function: '12',
        ),
      );

      rc5Encoder.commitSuccessfulTransmission(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'RC5',
          device: '29',
          subdevice: '-1',
          function: '12',
        ),
      );

      final second = rc5Encoder.encode(
        const IrCommand(
          functionName: 'VOLUME_UP',
          protocol: 'RC5',
          device: '29',
          subdevice: '-1',
          function: '16',
        ),
      );

      final firstLevels = [
        false,
        ...expandSignalLevels(first.pattern, 889),
      ];
      final secondLevels = [
        false,
        ...expandSignalLevels(second.pattern, 889),
      ];

      expect(decodeManchesterBits(firstLevels, 4, 1), 0);
      expect(decodeManchesterBits(secondLevels, 4, 1), 1);
    });
  });

  group('RC6 encoding', () {
    test('encodes Mode 0 header, address and command', () {
      final rc6Encoder = IrProtocolEncoder();

      final signal = rc6Encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'RC6',
          device: '0',
          subdevice: '-1',
          function: '12',
        ),
      );

      expect(signal.frequency, 36000);
      expect(signal.pattern.take(2).toList(), [2664, 888]);
      expect(signal.hasValidPattern, isTrue);
      expect(signal.duration, lessThan(2000000));

      final levels = expandSignalLevels(signal.pattern, 444);

      if (levels.length.isOdd) {
        levels.add(false);
      }

      expect(levels.take(6), everyElement(isTrue));
      expect(levels.skip(6).take(2), everyElement(isFalse));

      // Start bit + Mode 000.
      expect(
          decodeManchesterBits(
            levels,
            8,
            4,
            markSpaceIsOne: true,
          ),
          8);

      // First toggle is 0: space 2T, mark 2T.
      expect(levels.skip(16).take(2), everyElement(isFalse));
      expect(levels.skip(18).take(2), everyElement(isTrue));

      expect(
          decodeManchesterBits(
            levels,
            20,
            8,
            markSpaceIsOne: true,
          ),
          0);
      expect(
          decodeManchesterBits(
            levels,
            36,
            8,
            markSpaceIsOne: true,
          ),
          12);
    });

    test('toggles after successful transmission is committed', () {
      final rc6Encoder = IrProtocolEncoder();

      const command = IrCommand(
        functionName: 'POWER',
        protocol: 'RC6',
        device: '255',
        subdevice: '-1',
        function: '12',
      );

      final first = rc6Encoder.encode(command);
      final repeatedBeforeCommit = rc6Encoder.encode(command);

      final firstLevels = expandSignalLevels(first.pattern, 444);
      final repeatedLevels = expandSignalLevels(
        repeatedBeforeCommit.pattern,
        444,
      );

      expect(firstLevels[16], isFalse);
      expect(repeatedLevels[16], isFalse);

      rc6Encoder.commitSuccessfulTransmission(command);

      final second = rc6Encoder.encode(command);
      final secondLevels = expandSignalLevels(second.pattern, 444);

      expect(secondLevels[16], isTrue);
    });

    test('rejects a function outside the eight-bit range', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'RC6',
            device: '0',
            subdevice: '-1',
            function: '256',
          ),
        ),
        throwsRangeError,
      );
    });
  });

  group('Sharp encoding', () {
    test('encodes both halves with complemented function', () {
      final signal = encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'Sharp',
          device: '17',
          subdevice: '-1',
          function: '198',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.length, 63);
      expect(signal.pattern.first, 264);
      expect(signal.pattern[30], 264);
      expect(signal.pattern[31], 264 * 165);
      expect(signal.pattern[32], 264);
      expect(signal.pattern.last, 264);
      expect(signal.hasValidPattern, isTrue);

      // First half: D, F, fixed field 01.
      expect(
        decodeProtocolBits(
          signal.pattern,
          0,
          5,
          zeroSpace: 792,
          oneSpace: 1848,
        ),
        17,
      );

      expect(
        decodeProtocolBits(
          signal.pattern,
          10,
          8,
          zeroSpace: 792,
          oneSpace: 1848,
        ),
        198,
      );

      expect(
        decodeProtocolBits(
          signal.pattern,
          26,
          2,
          zeroSpace: 792,
          oneSpace: 1848,
        ),
        1,
      );

      // Second half: D, inverse F, fixed field 10.
      expect(
        decodeProtocolBits(
          signal.pattern,
          32,
          5,
          zeroSpace: 792,
          oneSpace: 1848,
        ),
        17,
      );

      expect(
        decodeProtocolBits(
          signal.pattern,
          42,
          8,
          zeroSpace: 792,
          oneSpace: 1848,
        ),
        198 ^ 0xFF,
      );

      expect(
        decodeProtocolBits(
          signal.pattern,
          58,
          2,
          zeroSpace: 792,
          oneSpace: 1848,
        ),
        2,
      );
    });

    test('rejects an address outside the five-bit range', () {
      expect(
        () => encoder.encode(
          const IrCommand(
            functionName: 'INVALID',
            protocol: 'Sharp',
            device: '32',
            subdevice: '-1',
            function: '1',
          ),
        ),
        throwsRangeError,
      );
    });
  });

  group('Protocol registry', () {
    test('recognizes all Attempt 1 protocols', () {
      for (final protocol in [
        'NEC',
        'NEC1',
        'Samsung20',
        'Sony12',
        'Sony15',
        'JVC',
        'Panasonic',
        'Samsung',
        'Apple',
        'Aiwa',
        'RCA',
        'RC5',
        'RC6',
        'Sharp',
      ]) {
        expect(
          IrProtocolEncoder.supportsProtocol(protocol),
          isTrue,
          reason: '$protocol should be supported',
        );
      }
    });

    test('normalizes protocol names', () {
      expect(IrProtocolEncoder.supportsProtocol('samsung-20'), isTrue);
      expect(IrProtocolEncoder.supportsProtocol('sony 12'), isTrue);
      expect(IrProtocolEncoder.supportsProtocol('unknown'), isFalse);
    });
  });

  test('rejects unsupported protocols', () {
    expect(
      () => encoder.encode(
        const IrCommand(
          functionName: 'POWER',
          protocol: 'UNKNOWN',
          device: '1',
          subdevice: '1',
          function: '1',
        ),
      ),
      throwsA(isA<UnsupportedError>()),
    );
  });

  test('NEC handles standard address with subdevice -1', () {
    const command = IrCommand(
      functionName: 'POWER',
      protocol: 'NEC',
      device: '4',
      subdevice: '-1',
      function: '196',
    );

    final signal = encoder.encode(command);

    // NEC standard address: 4 followed by its 8-bit inverse (251).
    expect(signal.pattern.length, 67);

    final dataPattern = signal.pattern.sublist(2, 66);

    // First data byte is device 4 (LSB-first: 0, 0, 1...).
    expect(dataPattern[1], 560);
    expect(dataPattern[3], 560);
    expect(dataPattern[5], 1690);

    // Second data byte is inverse device 251 (LSB-first: 1, 1...).
    expect(dataPattern[17], 1690);
    expect(dataPattern[19], 1690);
  });
}
