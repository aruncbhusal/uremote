
import 'package:flutter/services.dart';

import '../models/ir_signal.dart';
import 'ir_hardware_service.dart';

class IrTransmitter {
  static const MethodChannel _channel =
      MethodChannel('np.com.acb.uremote/ir');

  final IrHardwareService _hardwareService;

  IrTransmitter({
    IrHardwareService? hardwareService,
  }) : _hardwareService = hardwareService ?? IrHardwareService();

  /// Sends an encoded IR signal through the Android IR emitter.
  ///
  /// Selects the nearest carrier frequency supported by the hardware.
  Future<int> transmit(IrSignal signal) async {
    if (!signal.hasValidPattern) {
      throw ArgumentError('Invalid IR signal pattern.');
    }

    if (!signal.isWithinAndroidDurationLimit) {
      throw ArgumentError(
        'IR signal duration must be shorter than two seconds.',
      );
    }

    final capabilities = await _hardwareService.getCapabilities();

    if (!capabilities.serviceAvailable || !capabilities.hasIrEmitter) {
      throw PlatformException(
        code: 'IR_EMITTER_UNAVAILABLE',
        message: 'No usable IR emitter was detected.',
      );
    }

    final frequency = _selectSupportedFrequency(
      signal.frequency,
      capabilities.carrierFrequencyRanges,
    );

    if (frequency == null) {
      throw PlatformException(
        code: 'UNSUPPORTED_IR_FREQUENCY',
        message:
            'No supported hardware frequency is available for '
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

  /// Finds the supported frequency closest to the requested frequency.
  ///
  /// For a frequency range, the requested value is clamped to that range.
  /// Among all possible candidates, the closest one is selected.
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
      final candidate = requestedFrequency.clamp(
        range.minFrequency,
        range.maxFrequency,
      );

      final difference = (candidate - requestedFrequency).abs();

      if (difference < smallestDifference) {
        smallestDifference = difference.toDouble();
        bestFrequency = candidate;
      }
    }

    return bestFrequency;
  }
}
