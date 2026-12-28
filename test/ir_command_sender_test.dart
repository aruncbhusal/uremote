import 'package:flutter_test/flutter_test.dart';

import 'package:uremote/models/ir_command.dart';
import 'package:uremote/models/ir_signal.dart';
import 'package:uremote/services/ir_command_sender.dart';
import 'package:uremote/services/ir_hardware_service.dart';
import 'package:uremote/services/ir_transmitter.dart';

class _FakeIrTransmitter extends IrTransmitter {
  _FakeIrTransmitter(this.returnedFrequency) : super();

  final int returnedFrequency;
  IrSignal? receivedSignal;
  IrHardwareCapabilities? receivedCapabilities;

  @override
  Future<int> transmit(
    IrSignal signal, {
    IrHardwareCapabilities? capabilities,
  }) async {
    receivedSignal = signal;
    receivedCapabilities = capabilities;
    return returnedFrequency;
  }
}

void main() {
  group('IrCommandSender', () {
    test('encodes and sends a NEC command', () async {
      final transmitter = _FakeIrTransmitter(38000);
      final sender = IrCommandSender(transmitter: transmitter);

      const command = IrCommand(
        functionName: 'POWER_TOGGLE',
        protocol: 'NEC',
        device: '4',
        subdevice: '-1',
        function: '8',
      );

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

      final result = await sender.send(
        command,
        capabilities: capabilities,
      );

      expect(transmitter.receivedSignal, isNotNull);
      expect(transmitter.receivedSignal!.frequency, 38000);
      expect(transmitter.receivedSignal!.pattern.length, 67);

      expect(result.commandName, 'POWER_TOGGLE');
      expect(result.protocol, 'NEC');
      expect(result.requestedFrequency, 38000);
      expect(result.transmittedFrequency, 38000);
      expect(result.patternLength, 67);
      expect(transmitter.receivedCapabilities, same(capabilities));
      expect(result.totalDuration, transmitter.receivedSignal!.duration);
    });

    test('encodes and sends a Samsung20 command', () async {
      final transmitter = _FakeIrTransmitter(38400);
      final sender = IrCommandSender(transmitter: transmitter);

      const command = IrCommand(
        functionName: 'TEMP +',
        protocol: 'Samsung20',
        device: '1',
        subdevice: '8',
        function: '50',
      );

      final result = await sender.send(command);

      expect(transmitter.receivedSignal, isNotNull);
      expect(transmitter.receivedSignal!.frequency, 38400);
      expect(transmitter.receivedSignal!.pattern.length, 43);

      expect(result.commandName, 'TEMP +');
      expect(result.protocol, 'Samsung20');
      expect(result.requestedFrequency, 38400);
      expect(result.transmittedFrequency, 38400);
      expect(result.patternLength, 43);
    });

    test('does not transmit an unsupported protocol', () async {
      final transmitter = _FakeIrTransmitter(38000);
      final sender = IrCommandSender(transmitter: transmitter);

      const command = IrCommand(
        functionName: 'POWER',
        protocol: 'UNKNOWN',
        device: '1',
        subdevice: '-1',
        function: '1',
      );

      await expectLater(
        sender.send(command),
        throwsA(isA<UnsupportedError>()),
      );

      expect(transmitter.receivedSignal, isNull);
    });
  });
}
