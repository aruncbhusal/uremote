import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';

import 'package:uremote/models/ir_command.dart';
import 'package:uremote/models/ir_signal.dart';
import 'package:uremote/services/ir_command_sender.dart';
import 'package:uremote/services/ir_hardware_service.dart';
import 'package:uremote/services/ir_transmitter.dart';
import 'package:uremote/services/ir_protocol_encoder.dart';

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

class _FailingIrTransmitter extends IrTransmitter {
  _FailingIrTransmitter() : super();

  @override
  Future<int> transmit(
    IrSignal signal, {
    IrHardwareCapabilities? capabilities,
  }) async {
    throw PlatformException(
      code: 'IR_TRANSMISSION_NOT_CONFIRMED',
    );
  }
}

class _GatedIrTransmitter extends IrTransmitter {
  _GatedIrTransmitter() : super();

  final List<IrSignal> receivedSignals = [];
  final Completer<void> firstTransmissionStarted = Completer<void>();
  final Completer<void> releaseFirstTransmission = Completer<void>();

  @override
  Future<int> transmit(
    IrSignal signal, {
    IrHardwareCapabilities? capabilities,
  }) async {
    receivedSignals.add(signal);

    if (receivedSignals.length == 1) {
      firstTransmissionStarted.complete();
      await releaseFirstTransmission.future;
    }

    return signal.frequency;
  }
}

List<bool> _expandSignalLevels(List<int> pattern, int unit) {
  final levels = <bool>[];

  for (var i = 0; i < pattern.length; i++) {
    levels.addAll(
      List<bool>.filled(pattern[i] ~/ unit, i.isEven),
    );
  }

  return levels;
}

int _decodeRc5Toggle(List<bool> levels) {
  // RC5 start bit and field bit precede the toggle bit.
  final first = levels[4];
  final second = levels[5];

  if (first == second) {
    throw StateError('Invalid RC5 Manchester toggle bit.');
  }

  return first ? 0 : 1;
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

    test('does not advance RC5 toggle when transmission fails', () async {
      final encoder = IrProtocolEncoder();
      final failingSender = IrCommandSender(
        encoder: encoder,
        transmitter: _FailingIrTransmitter(),
      );

      const command = IrCommand(
        functionName: 'POWER',
        protocol: 'RC5',
        device: '23',
        subdevice: '-1',
        function: '12',
      );

      await expectLater(
        failingSender.send(command),
        throwsA(isA<PlatformException>()),
      );

      // A fresh encoder shares the same app-session toggle state.
      final verificationEncoder = IrProtocolEncoder();

      final signal = verificationEncoder.encode(command);
      final levels = <bool>[
        false,
        ..._expandSignalLevels(signal.pattern, 889),
      ];

      expect(_decodeRc5Toggle(levels), 0);
    });

    test('serializes concurrent RC5 sends and alternates toggles', () async {
      final transmitter = _GatedIrTransmitter();
      final sender = IrCommandSender(transmitter: transmitter);

      const command = IrCommand(
        functionName: 'POWER',
        protocol: 'RC5',
        device: '21',
        subdevice: '-1',
        function: '12',
      );

      final firstSend = sender.send(command);

      await transmitter.firstTransmissionStarted.future;

      final secondSend = sender.send(command);

      // The second send must wait for the first transmission to finish.
      await Future<void>.delayed(Duration.zero);
      expect(transmitter.receivedSignals.length, 1);

      transmitter.releaseFirstTransmission.complete();

      await Future.wait([firstSend, secondSend]);

      expect(transmitter.receivedSignals.length, 2);

      final firstLevels = <bool>[
        false,
        ..._expandSignalLevels(transmitter.receivedSignals[0].pattern, 889),
      ];

      final secondLevels = <bool>[
        false,
        ..._expandSignalLevels(transmitter.receivedSignals[1].pattern, 889),
      ];

      expect(_decodeRc5Toggle(firstLevels), 0);
      expect(_decodeRc5Toggle(secondLevels), 1);
    });
  });
}
