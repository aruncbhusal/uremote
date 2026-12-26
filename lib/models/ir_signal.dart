
class IrSignal {
  final int frequency;
  final List<int> pattern;

  const IrSignal({
    required this.frequency,
    required this.pattern,
  });

  /// Total signal duration in microseconds.
  int get duration =>
      pattern.fold(0, (total, value) => total + value);

  /// Validates the carrier frequency and alternating mark/space timings.
  /// Patterns start and end with a mark, so they must contain an odd
  /// number of positive timing values.
  bool get hasValidPattern {
    return frequency > 0 &&
        pattern.isNotEmpty &&
        pattern.length.isOdd &&
        pattern.every((duration) => duration > 0);
  }

  /// Android transmits patterns shorter than two seconds.
  bool get isWithinAndroidDurationLimit => duration < 2000000;
}
