import 'dart:async';

import '../models/ir_command.dart';
import 'ir_hardware_service.dart';
import 'ir_protocol_encoder.dart';
import 'ir_transmitter.dart';

class IrCommandSendResult {
  final String commandName;
  final String protocol;
  final int requestedFrequency;
  final int transmittedFrequency;
  final int patternLength;
  final int totalDuration;

  const IrCommandSendResult({
    required this.commandName,
    required this.protocol,
    required this.requestedFrequency,
    required this.transmittedFrequency,
    required this.patternLength,
    required this.totalDuration,
  });
}

class IrCommandSender {
  final IrProtocolEncoder _encoder;
  final IrTransmitter _transmitter;

  // Shared across sender instances because encoder toggle state is shared too.
  static final Map<String, Future<void>> _sendQueues = {};

  IrCommandSender({
    IrProtocolEncoder? encoder,
    IrTransmitter? transmitter,
  })  : _encoder = encoder ?? IrProtocolEncoder(),
        _transmitter = transmitter ?? IrTransmitter();

  String _queueKey(IrCommand command) {
    final protocol =
        command.protocol.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

    return '$protocol:${command.device.trim()}:${command.subdevice.trim()}';
  }

  Future<IrCommandSendResult> send(
    IrCommand command, {
    IrHardwareCapabilities? capabilities,
  }) async {
    final key = _queueKey(command);
    final previous = _sendQueues[key] ?? Future<void>.value();
    final release = Completer<void>();

    _sendQueues[key] = release.future;

    try {
      await previous;

      final signal = _encoder.encode(command);

      final transmittedFrequency = await _transmitter.transmit(
        signal,
        capabilities: capabilities,
      );

      // Commit only after the transmitter confirms success.
      _encoder.commitSuccessfulTransmission(command);

      return IrCommandSendResult(
        commandName: command.functionName,
        protocol: command.protocol,
        requestedFrequency: signal.frequency,
        transmittedFrequency: transmittedFrequency,
        patternLength: signal.pattern.length,
        totalDuration: signal.duration,
      );
    } finally {
      release.complete();

      if (identical(_sendQueues[key], release.future)) {
        _sendQueues.remove(key);
      }
    }
  }
}
