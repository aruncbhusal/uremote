import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/repositories/device_repository.dart';
import 'package:uremote/services/ir_protocol_encoder.dart';
import 'package:uremote/models/ir_command.dart';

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

  test('source-verified profiles preserve command identities', () async {
    Future<List<IrCommand>> loadProfile(
      String category,
      String brand,
      String filename,
    ) async {
      final repository = DeviceRepository.instance;
      final profiles = await repository.getProfiles(category, brand);
      final profile = profiles.singleWhere((p) => p.filename == filename);
      return repository.getCommands(profile);
    }

    final benQ = await loadProfile(
      'Projector',
      'BenQ',
      'BenQ_Universal.csv',
    );

    expect(
      benQ.any((command) => command.functionName == 'KEY_BACK'),
      isFalse,
    );
    expect(
      benQ
          .singleWhere((command) => command.functionName == 'CURSOR_LEFT')
          .function,
      '13',
    );

    final aoc = await loadProfile(
      'TV',
      'AOC',
      'AOC_Universal.csv',
    );

    expect(
      aoc.where((command) => [
            'KEY_VOLUME_UP',
            'KEY_VOLUME_DOWN',
            'KEY_CHANNEL_UP',
            'KEY_CHANNEL_DOWN',
          ].contains(command.functionName)),
      isEmpty,
    );

    expect(
      aoc
          .singleWhere((command) => command.functionName == 'PLUSMINUS')
          .function,
      '75',
    );

    final nec = await loadProfile(
      'Projector',
      'NEC',
      'NEC_Professional.csv',
    );

    expect(nec, isNotEmpty);
    expect(nec.every((command) => command.protocol == 'NEC1'), isTrue);
    expect(
      nec.map((command) => command.function).toSet(),
      hasLength(nec.length),
    );

    expect(
      nec.any((command) => [
            'POWER_OFF',
            'KEY_DISPLAY',
            'KEY_ENTER',
            'SOUND_MUTE',
            'PICTURE_MUTE',
          ].contains(command.functionName)),
      isFalse,
    );
  });
}
