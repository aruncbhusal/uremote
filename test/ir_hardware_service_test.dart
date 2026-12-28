import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/services/ir_hardware_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('np.com.acb.uremote/ir');

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('IrHardwareService', () {
    test('caches successful capability detection', () async {
      var callCount = 0;

      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getIrCapabilities');
        callCount++;

        return {
          'serviceAvailable': true,
          'hasIrEmitter': true,
          'carrierFrequencyRanges': [
            {
              'minFrequency': 38000,
              'maxFrequency': 40000,
            },
          ],
        };
      });

      final service = IrHardwareService();

      final first = await service.getCapabilities();
      final second = await service.getCapabilities();

      expect(callCount, 1);
      expect(identical(first, second), isTrue);
      expect(first.serviceAvailable, isTrue);
      expect(first.hasIrEmitter, isTrue);
      expect(first.carrierFrequencyRanges.single.minFrequency, 38000);
    });

    test('shares an in-flight capability request', () async {
      var callCount = 0;

      messenger.setMockMethodCallHandler(channel, (call) async {
        callCount++;

        return {
          'serviceAvailable': true,
          'hasIrEmitter': true,
          'carrierFrequencyRanges': [],
        };
      });

      final service = IrHardwareService();

      final firstRequest = service.getCapabilities();
      final secondRequest = service.getCapabilities();

      final results = await Future.wait([
        firstRequest,
        secondRequest,
      ]);

      expect(callCount, 1);
      expect(identical(results[0], results[1]), isTrue);
    });

    test('retries capability detection after a failed request', () async {
      var callCount = 0;

      messenger.setMockMethodCallHandler(channel, (call) async {
        callCount++;

        if (callCount == 1) {
          throw PlatformException(code: 'TEMPORARY_FAILURE');
        }

        return {
          'serviceAvailable': true,
          'hasIrEmitter': true,
          'carrierFrequencyRanges': [],
        };
      });

      final service = IrHardwareService();

      await expectLater(
        service.getCapabilities(),
        throwsA(isA<PlatformException>()),
      );

      final capabilities = await service.getCapabilities();

      expect(callCount, 2);
      expect(capabilities.serviceAvailable, isTrue);
    });
  });
}
