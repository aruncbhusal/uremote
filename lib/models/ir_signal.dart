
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
  bool get hasValidPattern {
    return frequency > 0 &&
        pattern.isNotEmpty &&
        pattern.every((duration) => duration > 0);
  }

  /// Android transmits patterns shorter than two seconds.
  bool get isWithinAndroidDurationLimit => duration < 2000000;
}
