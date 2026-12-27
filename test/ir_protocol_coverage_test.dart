import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/repositories/device_repository.dart';
import 'package:uremote/services/ir_protocol_encoder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every command in every IRDB profile encodes into a valid signal',
      () async {
    final repository = DeviceRepository.instance;
    final encoder = IrProtocolEncoder();

    final failures = <String>[];
    final profilePaths = <String>{};

    var profileCount = 0;
    var commandCount = 0;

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
            commandCount++;

            final context = '${profile.assetPath}: ${command.functionName} '
                '[${command.protocol}, device=${command.device}, '
                'subdevice=${command.subdevice}, '
                'function=${command.function}]';

            try {
              final signal = encoder.encode(command);

              if (!signal.hasValidPattern) {
                failures.add('$context: invalid signal pattern or frequency.');
              }

              if (!signal.isWithinAndroidDurationLimit) {
                failures.add(
                  '$context: signal duration ${signal.duration} us '
                  'exceeds Android\'s 2-second limit.',
                );
              }
            } catch (error) {
              failures.add('$context: $error');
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
    expect(commandCount, greaterThan(0));

    expect(
      failures,
      isEmpty,
      reason: 'Failed to encode ${failures.length} command(s) '
          'out of $commandCount:\n${failures.join('\n')}',
    );
  });
}
