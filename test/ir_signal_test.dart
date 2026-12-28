import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/models/ir_signal.dart';

void main() {
  group('IrSignal validation', () {
    test('accepts a valid odd-length pattern', () {
      const signal = IrSignal(
        frequency: 38000,
        pattern: [9000, 4500, 560],
      );

      expect(signal.hasValidPattern, isTrue);
    });

    test('rejects an empty pattern', () {
      const signal = IrSignal(
        frequency: 38000,
        pattern: [],
      );

      expect(signal.hasValidPattern, isFalse);
    });

    test('rejects an even-length pattern', () {
      const signal = IrSignal(
        frequency: 38000,
        pattern: [9000, 4500],
      );

      expect(signal.hasValidPattern, isFalse);
    });

    test('rejects zero or negative durations', () {
      for (final duration in [0, -1]) {
        final signal = IrSignal(
          frequency: 38000,
          pattern: [9000, duration, 560],
        );

        expect(signal.hasValidPattern, isFalse);
      }
    });

    test('rejects non-positive carrier frequencies', () {
      for (final frequency in [0, -38000]) {
        final signal = IrSignal(
          frequency: frequency,
          pattern: [9000, 4500, 560],
        );

        expect(signal.hasValidPattern, isFalse);
      }
    });

    test('enforces Android two-second duration limit', () {
      const valid = IrSignal(
        frequency: 38000,
        pattern: [999999, 999999, 1],
      );

      const invalid = IrSignal(
        frequency: 38000,
        pattern: [1000000, 999999, 1],
      );

      expect(valid.isWithinAndroidDurationLimit, isTrue);
      expect(invalid.isWithinAndroidDurationLimit, isFalse);
    });
  });
}
