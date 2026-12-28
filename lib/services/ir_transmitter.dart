import 'package:flutter/services.dart';

import '../models/ir_signal.dart';
import 'ir_hardware_service.dart';

class IrTransmitter {
  static const MethodChannel _channel = MethodChannel('np.com.acb.uremote/ir');

  static const double _maxCarrierFrequencyDeviation = 0.02;

  final IrHardwareService _hardwareService;

  IrTransmitter({
    IrHardwareService? hardwareService,
  }) : _hardwareService = hardwareService ?? IrHardwareService();

  /// Sends an encoded IR signal through the Android IR emitter.
  ///
  /// A nearby hardware-supported frequency may be used, but only
  /// within the configured relative deviation limit.
  ///
  /// Callers that have already retrieved hardware capabilities may supply
  /// them to avoid repeating the platform capability query.
  Future<int> transmit(
    IrSignal signal, {
    IrHardwareCapabilities? capabilities,
  }) async {
    if (!signal.hasValidPattern) {
      throw ArgumentError('Invalid IR signal pattern.');
    }

    if (!signal.isWithinAndroidDurationLimit) {
      throw ArgumentError(
        'IR signal duration must be shorter than two seconds.',
      );
    }

    final hardware = capabilities ?? await _hardwareService.getCapabilities();

    if (!hardware.serviceAvailable || !hardware.hasIrEmitter) {
      throw PlatformException(
        code: 'IR_EMITTER_UNAVAILABLE',
        message: 'No usable IR emitter was detected.',
      );
    }

    final frequency = _selectSupportedFrequency(
      signal.frequency,
      hardware.carrierFrequencyRanges,
    );

    if (frequency == null) {
      throw PlatformException(
        code: 'UNSUPPORTED_IR_FREQUENCY',
        message: 'No hardware-supported frequency is sufficiently close to '
            '${signal.frequency} Hz.',
      );
    }

    final transmitted = await _channel.invokeMethod<bool>(
      'transmit',
      {
        'frequency': frequency,
        'pattern': signal.pattern,
      },
    );

    if (transmitted != true) {
      throw PlatformException(
        code: 'IR_TRANSMISSION_NOT_CONFIRMED',
        message: 'Android did not confirm the IR transmission.',
      );
    }

    return frequency;
  }

  int? _selectSupportedFrequency(
    int requestedFrequency,
    List<IrFrequencyRange> supportedRanges,
  ) {
    if (supportedRanges.isEmpty) {
      return null;
    }

    int? bestFrequency;
    var smallestDifference = double.infinity;

    for (final range in supportedRanges) {
      if (range.minFrequency > range.maxFrequency) {
        continue;
      }

      final candidate = requestedFrequency.clamp(
        range.minFrequency,
        range.maxFrequency,
      );

      final difference = (candidate - requestedFrequency).abs();
      final relativeDeviation = difference / requestedFrequency;

      if (relativeDeviation > _maxCarrierFrequencyDeviation) {
        continue;
      }

      if (difference < smallestDifference) {
        smallestDifference = difference.toDouble();
        bestFrequency = candidate;
      }
    }

    return bestFrequency;
  }
}
