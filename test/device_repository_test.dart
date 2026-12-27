import 'package:flutter_test/flutter_test.dart';
import 'package:uremote/repositories/device_repository.dart';

void main() {
  group('DeviceRepository.parseCommands', () {
    test('parses the standard IRDB column order', () {
      const csv = '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,4,-1,196
''';

      final commands = DeviceRepository.parseCommands(csv);

      expect(commands, hasLength(1));
      expect(commands.single.functionName, 'POWER_ON');
      expect(commands.single.protocol, 'NEC');
      expect(commands.single.device, '4');
      expect(commands.single.subdevice, '-1');
      expect(commands.single.function, '196');
    });

    test('parses reordered headers correctly', () {
      const csv = '''
function,device,functionname,subdevice,protocol
196,4,POWER_ON,-1,NEC
''';

      final commands = DeviceRepository.parseCommands(csv);

      expect(commands, hasLength(1));
      expect(commands.single.functionName, 'POWER_ON');
      expect(commands.single.protocol, 'NEC');
      expect(commands.single.device, '4');
      expect(commands.single.subdevice, '-1');
      expect(commands.single.function, '196');
    });

    test('accepts normalized headers and additional columns', () {
      const csv = '''
Function Name,Protocol,Device,Subdevice,Function,Description
POWER_ON,NEC,4,-1,196,Power button
''';

      final commands = DeviceRepository.parseCommands(csv);

      expect(commands, hasLength(1));
      expect(commands.single.functionName, 'POWER_ON');
      expect(commands.single.function, '196');
    });

    test('ignores completely empty rows', () {
      const csv = '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,4,-1,196

POWER_OFF,NEC,4,-1,197
''';

      final commands = DeviceRepository.parseCommands(csv);

      expect(commands, hasLength(2));
      expect(
        commands.map((command) => command.functionName),
        ['POWER_ON', 'POWER_OFF'],
      );
    });

    test('rejects a missing required header', () {
      const csv = '''
functionname,protocol,device,function
POWER_ON,NEC,4,196
''';

      expect(
        () => DeviceRepository.parseCommands(csv),
        throwsFormatException,
      );
    });

    test('rejects duplicate required headers', () {
      const csv = '''
functionname,protocol,device,subdevice,function,function
POWER_ON,NEC,4,-1,196,197
''';

      expect(
        () => DeviceRepository.parseCommands(csv),
        throwsFormatException,
      );
    });

    test('rejects rows missing a required trailing value', () {
      const csv = '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,4,-1
''';

      expect(
        () => DeviceRepository.parseCommands(csv),
        throwsFormatException,
      );
    });

    test('rejects empty required values', () {
      const csv = '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,4,,196
''';

      expect(
        () => DeviceRepository.parseCommands(csv),
        throwsFormatException,
      );
    });

    test('rejects non-integer numeric fields', () {
      for (final csv in [
        '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,abc,-1,196
''',
        '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,4,-1,xyz
''',
      ]) {
        expect(
          () => DeviceRepository.parseCommands(csv),
          throwsFormatException,
        );
      }
    });

    test('rejects an empty profile', () {
      expect(
        () => DeviceRepository.parseCommands(
          'functionname,protocol,device,subdevice,function\n',
        ),
        throwsFormatException,
      );
    });

    test('includes source and row context in validation errors', () {
      const csv = '''
functionname,protocol,device,subdevice,function
POWER_ON,NEC,invalid,-1,196
''';

      expect(
        () => DeviceRepository.parseCommands(
          csv,
          source: 'test_profile.csv',
        ),
        throwsA(
          isA<FormatException>()
              .having(
                (error) => error.message,
                'message',
                contains('test_profile.csv'),
              )
              .having(
                (error) => error.message,
                'message',
                contains('row 2'),
              ),
        ),
      );
    });
  });
}
