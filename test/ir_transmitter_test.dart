import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/models/ir_signal.dart';
import 'package:uremote/services/ir_hardware_service.dart';
import 'package:uremote/services/ir_transmitter.dart';

class FakeIrHardwareService extends IrHardwareService {
  final IrHardwareCapabilities capabilities;
  int callCount = 0;

  FakeIrHardwareService(this.capabilities);

  @override
  Future<IrHardwareCapabilities> getCapabilities() async {
    callCount++;
    return capabilities;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('np.com.acb.uremote/ir');

  const validSignal = IrSignal(
    frequency: 38000,
    pattern: [9000, 4500, 560],
  );

  const availableHardware = IrHardwareCapabilities(
    serviceAvailable: true,
    hasIrEmitter: true,
    carrierFrequencyRanges: [
      IrFrequencyRange(
        minFrequency: 30000,
        maxFrequency: 30000,
      ),
      IrFrequencyRange(
        minFrequency: 38000,
        maxFrequency: 38000,
      ),
      IrFrequencyRange(
        minFrequency: 40000,
        maxFrequency: 40000,
      ),
      IrFrequencyRange(
        minFrequency: 56000,
        maxFrequency: 56000,
      ),
    ],
  );

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('IrTransmitter', () {
    test('rejects an invalid signal before checking hardware', () async {
      final transmitter = IrTransmitter();

      const invalidSignal = IrSignal(
        frequency: 38000,
        pattern: [9000, 0, 560],
      );

      await expectLater(
        transmitter.transmit(invalidSignal),
        throwsArgumentError,
      );
    });

    test('rejects signals exceeding Android duration limit', () async {
      final transmitter = IrTransmitter();

      const oversizedSignal = IrSignal(
        frequency: 38000,
        pattern: [1000000, 999999, 1],
      );

      await expectLater(
        transmitter.transmit(oversizedSignal),
        throwsArgumentError,
      );
    });

    test('rejects transmission when no IR emitter is available', () async {
      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(
          const IrHardwareCapabilities(
            serviceAvailable: true,
            hasIrEmitter: false,
            carrierFrequencyRanges: [],
          ),
        ),
      );

      await expectLater(
        transmitter.transmit(validSignal),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'IR_EMITTER_UNAVAILABLE',
          ),
        ),
      );
    });

    test('rejects transmission when no supported frequency exists', () async {
      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(
          const IrHardwareCapabilities(
            serviceAvailable: true,
            hasIrEmitter: true,
            carrierFrequencyRanges: [],
          ),
        ),
      );

      await expectLater(
        transmitter.transmit(validSignal),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'UNSUPPORTED_IR_FREQUENCY',
          ),
        ),
      );
    });

    test('selects the nearest supported frequency and transmits', () async {
      Map<dynamic, dynamic>? receivedArguments;

      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'transmit');
        receivedArguments = call.arguments as Map<dynamic, dynamic>;
        return true;
      });

      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(availableHardware),
      );

      final frequency = await transmitter.transmit(validSignal);

      expect(frequency, 38000);
      expect(receivedArguments?['frequency'], 38000);
      expect(receivedArguments?['pattern'], validSignal.pattern);
    });

    test('rejects transmission when Android returns false', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => false);

      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(availableHardware),
      );

      await expectLater(
        transmitter.transmit(validSignal),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'IR_TRANSMISSION_NOT_CONFIRMED',
          ),
        ),
      );
    });

    test('rejects transmission when Android returns null', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(availableHardware),
      );

      await expectLater(
        transmitter.transmit(validSignal),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'IR_TRANSMISSION_NOT_CONFIRMED',
          ),
        ),
      );
    });

    test('propagates native platform errors', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(
          code: 'IR_PERMISSION_ERROR',
          message: 'Permission denied.',
        );
      });

      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(availableHardware),
      );

      await expectLater(
        transmitter.transmit(validSignal),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'IR_PERMISSION_ERROR',
          ),
        ),
      );
    });

    test('rejects transmission when IR service is unavailable', () async {
      final transmitter = IrTransmitter(
        hardwareService: FakeIrHardwareService(
          const IrHardwareCapabilities(
            serviceAvailable: false,
            hasIrEmitter: false,
            carrierFrequencyRanges: [],
          ),
        ),
      );

      await expectLater(
        transmitter.transmit(validSignal),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'IR_EMITTER_UNAVAILABLE',
          ),
        ),
      );
    });

    test('uses supplied capabilities without querying hardware again',
        () async {
      var transmissionRequested = false;

      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'transmit');
        transmissionRequested = true;
        return true;
      });

      final hardwareService = FakeIrHardwareService(
        const IrHardwareCapabilities(
          serviceAvailable: true,
          hasIrEmitter: true,
          carrierFrequencyRanges: [
            IrFrequencyRange(
              minFrequency: 38000,
              maxFrequency: 38000,
            ),
          ],
        ),
      );

      final transmitter = IrTransmitter(
        hardwareService: hardwareService,
      );

      final frequency = await transmitter.transmit(
        validSignal,
        capabilities: availableHardware,
      );

      expect(frequency, 38000);
      expect(hardwareService.callCount, 0);
      expect(transmissionRequested, isTrue);
    });
  });
}
