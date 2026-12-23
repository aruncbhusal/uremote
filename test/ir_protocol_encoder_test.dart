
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
