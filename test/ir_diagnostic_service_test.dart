
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/models/ir_signal.dart';
import 'package:uremote/services/ir_diagnostic_service.dart';
import 'package:uremote/services/ir_transmitter.dart';

class FakeIrTransmitter extends IrTransmitter {
  IrSignal? transmittedSignal;
  int frequencyToReturn = 38000;
  Object? errorToThrow;

  @override
  Future<int> transmit(IrSignal signal) async {
    transmittedSignal = signal;

    if (errorToThrow != null) {
      throw errorToThrow!;
    }

    return frequencyToReturn;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IrDiagnosticService', () {
    test('loads, encodes and transmits the projector power command',
        () async {
      final transmitter = FakeIrTransmitter();

      final service = IrDiagnosticService(
        transmitter: transmitter,
      );

      final result = await service.transmitProjectorPowerToggle();

      expect(transmitter.transmittedSignal, isNotNull);

      expect(result.commandName, 'POWER_TOGGLE');
      expect(result.protocol, 'NEC');
      expect(result.requestedFrequency, 38000);
      expect(result.transmittedFrequency, 38000);
      expect(result.patternLength, 67);
      expect(result.totalDuration, transmitter.transmittedSignal!.duration);
    });

    test('reports the actual frequency returned by the transmitter',
        () async {
      final transmitter = FakeIrTransmitter()
        ..frequencyToReturn = 40000;

      final service = IrDiagnosticService(
        transmitter: transmitter,
      );

      final result = await service.transmitProjectorPowerToggle();

      expect(result.requestedFrequency, 38000);
      expect(result.transmittedFrequency, 40000);
    });

    test('propagates transmission failures', () async {
      final transmitter = FakeIrTransmitter()
        ..errorToThrow = PlatformException(
          code: 'IR_EMITTER_UNAVAILABLE',
          message: 'No IR emitter detected.',
        );

      final service = IrDiagnosticService(
        transmitter: transmitter,
      );

      await expectLater(
        service.transmitProjectorPowerToggle(),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'IR_EMITTER_UNAVAILABLE',
          ),
        ),
      );
    });
  });
}
