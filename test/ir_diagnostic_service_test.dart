import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/models/ir_command.dart';
import 'package:uremote/services/ir_command_sender.dart';
import 'package:uremote/services/ir_diagnostic_service.dart';
import 'package:uremote/services/ir_hardware_service.dart';

class _FakeIrCommandSender extends IrCommandSender {
  IrCommand? receivedCommand;
  IrHardwareCapabilities? receivedCapabilities;
  Object? errorToThrow;

  @override
  Future<IrCommandSendResult> send(
    IrCommand command, {
    IrHardwareCapabilities? capabilities,
  }) async {
    receivedCommand = command;
    receivedCapabilities = capabilities;

    if (errorToThrow != null) {
      throw errorToThrow!;
    }

    return IrCommandSendResult(
      commandName: command.functionName,
      protocol: command.protocol,
      requestedFrequency: 38000,
      transmittedFrequency: 38000,
      patternLength: 67,
      totalDuration: 68000,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const capabilities = IrHardwareCapabilities(
    serviceAvailable: true,
    hasIrEmitter: true,
    carrierFrequencyRanges: [
      IrFrequencyRange(
        minFrequency: 38000,
        maxFrequency: 38000,
      ),
    ],
  );

  group('IrDiagnosticService', () {
    test('selects and delegates the InFocus projector power command', () async {
      final sender = _FakeIrCommandSender();
      final service = IrDiagnosticService(sender: sender);

      final result = await service.transmitProjectorPowerToggle(
        capabilities: capabilities,
      );

      expect(sender.receivedCommand, isNotNull);
      expect(sender.receivedCommand!.functionName, 'POWER_TOGGLE');
      expect(sender.receivedCommand!.protocol, 'NEC');
      expect(sender.receivedCapabilities, same(capabilities));

      expect(result.commandName, 'POWER_TOGGLE');
      expect(result.protocol, 'NEC');
    });

    test('propagates sender failures', () async {
      final sender = _FakeIrCommandSender()
        ..errorToThrow = PlatformException(
          code: 'IR_EMITTER_UNAVAILABLE',
          message: 'No IR emitter detected.',
        );

      final service = IrDiagnosticService(sender: sender);

      await expectLater(
        service.transmitProjectorPowerToggle(
          capabilities: capabilities,
        ),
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
