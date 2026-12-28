import '../models/device_profile.dart';
import '../repositories/device_repository.dart';
import 'ir_hardware_service.dart';
import 'ir_command_sender.dart';

class IrDiagnosticService {
  IrDiagnosticService({
    DeviceRepository? repository,
    IrCommandSender? sender,
  })  : _repository = repository ?? DeviceRepository.instance,
        _sender = sender ?? IrCommandSender();

  final DeviceRepository _repository;
  final IrCommandSender _sender;

  Future<IrCommandSendResult> transmitProjectorPowerToggle({
    required IrHardwareCapabilities capabilities,
  }) async {
    const profile = DeviceProfile(
      category: 'Projector',
      brand: 'InFocus',
      filename: 'InFocus_Modern.csv',
    );

    final commands = await _repository.getCommands(profile);

    final command = commands.firstWhere(
      (command) => command.functionName == 'POWER_TOGGLE',
      orElse: () => throw StateError(
        'POWER_TOGGLE was not found in the InFocus projector profile.',
      ),
    );

    return _sender.send(
      command,
      capabilities: capabilities,
    );
  }
}
