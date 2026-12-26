
import '../models/device_profile.dart';
import '../models/ir_command.dart';
import '../models/ir_signal.dart';
import '../repositories/device_repository.dart';
import 'ir_protocol_encoder.dart';
import 'ir_transmitter.dart';

class IrTransmissionDiagnosticResult {
  final String commandName;
  final String protocol;
  final int requestedFrequency;
  final int transmittedFrequency;
  final int patternLength;
  final int totalDuration;

  const IrTransmissionDiagnosticResult({
    required this.commandName,
    required this.protocol,
    required this.requestedFrequency,
    required this.transmittedFrequency,
    required this.patternLength,
    required this.totalDuration,
  });
}

class IrDiagnosticService {
  final DeviceRepository _repository;
  final IrProtocolEncoder _encoder;
  final IrTransmitter _transmitter;

  IrDiagnosticService({
    DeviceRepository? repository,
    IrProtocolEncoder? encoder,
    IrTransmitter? transmitter,
  })  : _repository = repository ?? DeviceRepository.instance,
        _encoder = encoder ?? IrProtocolEncoder(),
        _transmitter = transmitter ?? IrTransmitter();

  Future<IrTransmissionDiagnosticResult>
      transmitProjectorPowerToggle() async {
    const profile = DeviceProfile(
      category: 'Projector',
      brand: 'InFocus',
      filename: 'InFocus_Modern.csv',
    );

    final commands = await _repository.getCommands(profile);

    final IrCommand command = commands.firstWhere(
      (command) => command.functionName == 'POWER_TOGGLE',
      orElse: () => throw StateError(
        'POWER_TOGGLE was not found in the InFocus projector profile.',
      ),
    );

    final IrSignal signal = _encoder.encode(command);

    final transmittedFrequency = await _transmitter.transmit(signal);

    return IrTransmissionDiagnosticResult(
      commandName: command.functionName,
      protocol: command.protocol,
      requestedFrequency: signal.frequency,
      transmittedFrequency: transmittedFrequency,
      patternLength: signal.pattern.length,
      totalDuration: signal.duration,
    );
  }
}
