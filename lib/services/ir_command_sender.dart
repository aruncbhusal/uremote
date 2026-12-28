import '../models/ir_command.dart';
import '../models/ir_signal.dart';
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

  IrCommandSender({
    IrProtocolEncoder? encoder,
    IrTransmitter? transmitter,
  })  : _encoder = encoder ?? IrProtocolEncoder(),
        _transmitter = transmitter ?? IrTransmitter();

  Future<IrCommandSendResult> send(
    IrCommand command, {
    IrHardwareCapabilities? capabilities,
  }) async {
    final IrSignal signal = _encoder.encode(command);

    final transmittedFrequency = await _transmitter.transmit(
      signal,
      capabilities: capabilities,
    );

    return IrCommandSendResult(
      commandName: command.functionName,
      protocol: command.protocol,
      requestedFrequency: signal.frequency,
      transmittedFrequency: transmittedFrequency,
      patternLength: signal.pattern.length,
      totalDuration: signal.duration,
    );
  }
}
