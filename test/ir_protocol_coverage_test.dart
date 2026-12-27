import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/repositories/device_repository.dart';
import 'package:uremote/services/ir_protocol_encoder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every IRDB profile uses only supported protocols', () async {
    final repository = DeviceRepository.instance;
    final unsupported = <String>[];
    var profileCount = 0;
    final profilePaths = <String>{};

    final categories = await repository.getCategories();

    for (final category in categories) {
      final brands = await repository.getBrands(category);

      for (final brand in brands) {
        final profiles = await repository.getProfiles(category, brand);

        for (final profile in profiles) {
          profileCount++;
          profilePaths.add(profile.assetPath);

          final commands = await repository.getCommands(profile);

          for (final command in commands) {
            if (!IrProtocolEncoder.supportsProtocol(command.protocol)) {
              unsupported.add(
                '${profile.assetPath}: ${command.protocol}',
              );
            }
          }
        }
      }
    }

    expect(profileCount, 40);
    expect(
      profilePaths.length,
      40,
      reason: 'Expected 40 unique profiles, found ${profilePaths.length}.',
    );
    expect(
      unsupported,
      isEmpty,
      reason: 'Unsupported protocol entries:\n${unsupported.join('\n')}',
    );
  });
}
