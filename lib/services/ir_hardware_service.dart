import 'package:flutter/services.dart';

class IrFrequencyRange {
  final int minFrequency;
  final int maxFrequency;

  const IrFrequencyRange({
    required this.minFrequency,
    required this.maxFrequency,
  });

  factory IrFrequencyRange.fromMap(Map<dynamic, dynamic> map) {
    return IrFrequencyRange(
      minFrequency: map['minFrequency'] as int,
      maxFrequency: map['maxFrequency'] as int,
    );
  }

  @override
  String toString() => '$minFrequency–$maxFrequency Hz';
}

class IrHardwareCapabilities {
  final bool serviceAvailable;
  final bool hasIrEmitter;
  final List<IrFrequencyRange> carrierFrequencyRanges;

  const IrHardwareCapabilities({
    required this.serviceAvailable,
    required this.hasIrEmitter,
    required this.carrierFrequencyRanges,
  });

  factory IrHardwareCapabilities.fromMap(Map<dynamic, dynamic> map) {
    final ranges = map['carrierFrequencyRanges'] as List<dynamic>? ?? [];

    return IrHardwareCapabilities(
      serviceAvailable: map['serviceAvailable'] as bool? ?? false,
      hasIrEmitter: map['hasIrEmitter'] as bool? ?? false,
      carrierFrequencyRanges: ranges
          .map(
            (range) => IrFrequencyRange.fromMap(
              range as Map<dynamic, dynamic>,
            ),
          )
          .toList(),
    );
  }
}

class IrHardwareService {
  static const MethodChannel _channel = MethodChannel('np.com.acb.uremote/ir');

  Future<IrHardwareCapabilities>? _capabilitiesFuture;

  Future<IrHardwareCapabilities> getCapabilities() {
    return _capabilitiesFuture ??= _loadCapabilities();
  }

  Future<IrHardwareCapabilities> _loadCapabilities() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getIrCapabilities',
      );

      if (result == null) {
        throw PlatformException(
          code: 'EMPTY_IR_RESPONSE',
          message: 'Android returned an empty IR capability response.',
        );
      }

      return IrHardwareCapabilities.fromMap(result);
    } catch (_) {
      // Permit a retry if the platform query failed.
      _capabilitiesFuture = null;
      rethrow;
    }
  }
}
