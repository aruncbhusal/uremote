import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/models/ir_command.dart';
import 'package:uremote/services/ir_protocol_encoder.dart';

void main() {
  final encoder = IrProtocolEncoder();

  IrCommand command({
    required String protocol,
    required String device,
    required String subdevice,
    required String function,
  }) {
    return IrCommand(
      functionName: 'TEST',
      protocol: protocol,
      device: device,
      subdevice: subdevice,
      function: function,
    );
  }

  int decodePulseDistanceByte(
    List<int> pattern,
    int startIndex, {
    required int zeroSpace,
    required int oneSpace,
  }) {
    var value = 0;

    for (var bit = 0; bit < 8; bit++) {
      final space = pattern[startIndex + bit * 2 + 1];

      expect(
        space == zeroSpace || space == oneSpace,
        isTrue,
        reason: 'Unexpected space duration $space at bit $bit.',
      );

      if (space == oneSpace) {
        value |= 1 << bit;
      }
    }

    return value;
  }

  List<bool> expandSignalLevels(List<int> pattern, int unit) {
    final levels = <bool>[];

    for (var index = 0; index < pattern.length; index++) {
      final duration = pattern[index];

      expect(
        duration % unit,
        0,
        reason: '$duration is not a multiple of $unit.',
      );

      levels.addAll(
        List<bool>.filled(
          duration ~/ unit,
          index.isEven,
        ),
      );
    }

    return levels;
  }

  int decodeManchesterBits(
    List<bool> levels,
    int startHalfBit,
    int bitCount, {
    required bool markSpaceIsOne,
  }) {
    var value = 0;

    for (var bit = 0; bit < bitCount; bit++) {
      final first = levels[startHalfBit + bit * 2];
      final second = levels[startHalfBit + bit * 2 + 1];

      expect(
        first,
        isNot(second),
        reason: 'Invalid Manchester pair at bit $bit.',
      );

      final decodedBit = first == markSpaceIsOne ? 1 : 0;
      value = (value << 1) | decodedBit;
    }

    return value;
  }

  group('Panasonic protocol vector', () {
    test('encodes OEM bytes, address fields and XOR checksum', () {
      final signal = encoder.encode(
        command(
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
        (index) => decodePulseDistanceByte(
          signal.pattern,
          2 + index * 16,
          zeroSpace: 432,
          oneSpace: 1296,
        ),
      );

      expect(
        bytes,
        [0x02, 0x20, 135, 78, 23, 135 ^ 78 ^ 23],
      );

      expect(signal.pattern.last, 432);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('Apple protocol vector', () {
    test('encodes D, S, parity, F and remote ID in order', () {
      final signal = encoder.encode(
        command(
          protocol: 'Apple',
          device: '238',
          subdevice: '135',
          function: '1',
        ),
      );

      expect(signal.frequency, 38400);
      expect(signal.pattern.take(2).toList(), [9024, 4512]);
      expect(signal.pattern.length, 67);

      final device = decodePulseDistanceByte(
        signal.pattern,
        2,
        zeroSpace: 564,
        oneSpace: 1692,
      );

      final subdevice = decodePulseDistanceByte(
        signal.pattern,
        18,
        zeroSpace: 564,
        oneSpace: 1692,
      );

      expect(device, 238);
      expect(subdevice, 135);

      // C is at bit 16. F=0 and I=1 have odd parity,
      // therefore C=0 under this encoder's Apple mapping.
      expect(signal.pattern[34], 564);
      expect(signal.pattern[35], 564);

      final remoteId = decodePulseDistanceByte(
        signal.pattern,
        50,
        zeroSpace: 564,
        oneSpace: 1692,
      );

      expect(remoteId, 1);
      expect(signal.pattern.last, 564);
      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('Sharp protocol vector', () {
    test('emits both halves, stop marks and inter-frame gap', () {
      const device = 17;
      const function = 198;
      const unit = 264;

      final signal = encoder.encode(
        command(
          protocol: 'Sharp',
          device: '$device',
          subdevice: '-1',
          function: '$function',
        ),
      );

      expect(signal.frequency, 38000);
      expect(signal.pattern.length, 63);

      // First half: 15 data bits, stop mark, long gap.
      expect(signal.pattern[30], unit);
      expect(signal.pattern[31], unit * 165);

      // Second half begins after the gap.
      expect(signal.pattern[32], unit);
      expect(signal.pattern.last, unit);

      int decodeField(int startIndex, int bitCount) {
        var value = 0;

        for (var bit = 0; bit < bitCount; bit++) {
          final space = signal.pattern[startIndex + bit * 2 + 1];

          expect(
            space == unit * 3 || space == unit * 7,
            isTrue,
            reason: 'Unexpected Sharp space duration $space.',
          );

          if (space == unit * 7) {
            value |= 1 << bit;
          }
        }

        return value;
      }

      // First half: D, F, fixed field 01.
      expect(decodeField(0, 5), device);
      expect(decodeField(10, 8), function);
      expect(decodeField(26, 2), 1);

      // Second half: D, inverse F, fixed field 10.
      expect(decodeField(32, 5), device);
      expect(decodeField(42, 8), function ^ 0xFF);
      expect(decodeField(58, 2), 2);

      expect(signal.hasValidPattern, isTrue);
    });
  });

  group('RC5 protocol vector', () {
    test('encodes the extended-command field bit correctly', () {
      const address = 19;
      const extendedCommand = 0x4C;

      final signal = encoder.encode(
        command(
          protocol: 'RC5',
          device: '$address',
          subdevice: '-1',
          function: '$extendedCommand',
        ),
      );

      expect(signal.frequency, 36000);
      expect(signal.hasValidPattern, isTrue);

      // Restore the leading idle half-bit omitted by the encoder.
      final levels = [
        false,
        ...expandSignalLevels(signal.pattern, 889),
      ];

      // Restore the implicit trailing idle half-bit if necessary.
      if (levels.length < 28) {
        levels.addAll(List<bool>.filled(28 - levels.length, false));
      }

      expect(levels.length, 28);

      // RC5: start, field, toggle, 5-bit address, 6-bit command.
      expect(
        decodeManchesterBits(
          levels,
          0,
          1,
          markSpaceIsOne: false,
        ),
        1,
      );

      // Extended commands 64-127 use field bit 0.
      expect(
        decodeManchesterBits(
          levels,
          2,
          1,
          markSpaceIsOne: false,
        ),
        0,
      );

      expect(
        decodeManchesterBits(
          levels,
          4,
          1,
          markSpaceIsOne: false,
        ),
        0,
      );

      expect(
        decodeManchesterBits(
          levels,
          6,
          5,
          markSpaceIsOne: false,
        ),
        address,
      );

      expect(
        decodeManchesterBits(
          levels,
          16,
          6,
          markSpaceIsOne: false,
        ),
        extendedCommand & 0x3F,
      );
    });
  });

  group('RC6 protocol vector', () {
    test('encodes Mode 0 header and double-width toggle symbol', () {
      const address = 0x35;
      const function = 0xA6;

      final signal = encoder.encode(
        command(
          protocol: 'RC6',
          device: '$address',
          subdevice: '-1',
          function: '$function',
        ),
      );

      expect(signal.frequency, 36000);
      expect(signal.pattern.take(2).toList(), [2664, 888]);
      expect(signal.hasValidPattern, isTrue);

      final levels = expandSignalLevels(signal.pattern, 444);

      // Leader: 6T mark, 2T space.
      expect(levels.take(6), everyElement(isTrue));
      expect(levels.skip(6).take(2), everyElement(isFalse));

      // Start bit 1 followed by Mode 000.
      expect(
        decodeManchesterBits(
          levels,
          8,
          4,
          markSpaceIsOne: true,
        ),
        8,
      );

      // Initial toggle=0: space 2T followed by mark 2T.
      expect(
        levels.skip(16).take(4).toList(),
        [false, false, true, true],
      );

      // Address and command are transmitted MSB-first.
      expect(
        decodeManchesterBits(
          levels,
          20,
          8,
          markSpaceIsOne: true,
        ),
        address,
      );

      expect(
        decodeManchesterBits(
          levels,
          36,
          8,
          markSpaceIsOne: true,
        ),
        function,
      );
    });
  });
}
