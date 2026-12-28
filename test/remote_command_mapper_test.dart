import 'package:flutter_test/flutter_test.dart';

import 'package:uremote/models/ir_command.dart';
import 'package:uremote/services/remote_command_mapper.dart';

IrCommand command(String name) {
  return IrCommand(
    functionName: name,
    protocol: 'NEC',
    device: '123',
    subdevice: '2',
    function: '25',
  );
}

void main() {
  group('RemoteCommandMapper', () {
    test('discrete power commands do not become a toggle', () {
      final mapper = RemoteCommandMapper([
        command('POWER_ON'),
        command('POWER_OFF'),
      ]);

      expect(mapper.resolve(RemoteAction.power), isNull);

      expect(
        mapper.resolve(RemoteAction.powerOn)?.functionName,
        'POWER_ON',
      );

      expect(
        mapper.resolve(RemoteAction.powerOff)?.functionName,
        'POWER_OFF',
      );
    });

    test('toggle command maps independently of discrete power', () {
      final mapper = RemoteCommandMapper([
        command('POWER_TOGGLE'),
        command('POWER_ON'),
        command('POWER_OFF'),
      ]);

      expect(
        mapper.resolve(RemoteAction.power)?.functionName,
        'POWER_TOGGLE',
      );

      expect(
        mapper.resolve(RemoteAction.powerOn)?.functionName,
        'POWER_ON',
      );

      expect(
        mapper.resolve(RemoteAction.powerOff)?.functionName,
        'POWER_OFF',
      );
    });

    test('InFocus Legacy power semantics are represented correctly', () {
      final mapper = RemoteCommandMapper([
        command('POWER_ON'),
        command('POWER_OFF'),
        command('KEY_MENU'),
        command('KEY_OK'),
        command('CURSOR_UP'),
      ]);

      expect(mapper.supports(RemoteAction.power), isFalse);
      expect(mapper.supports(RemoteAction.powerOn), isTrue);
      expect(mapper.supports(RemoteAction.powerOff), isTrue);

      expect(mapper.supports(RemoteAction.menu), isTrue);
      expect(mapper.supports(RemoteAction.select), isTrue);
      expect(mapper.supports(RemoteAction.up), isTrue);
    });

    test('normalizes existing IRDB aliases', () {
      final mapper = RemoteCommandMapper([
        command('ON/OFF'),
        command('TEMP/TIME +'),
        command('FAN SPEED'),
        command('KEY_UP_VOLUMEUP'),
      ]);

      expect(mapper.supports(RemoteAction.power), isTrue);
      expect(mapper.supports(RemoteAction.temperatureUp), isTrue);
      expect(mapper.supports(RemoteAction.fanSpeed), isTrue);
      expect(mapper.supports(RemoteAction.volumeUp), isTrue);
    });

    test('unsupported actions resolve to null', () {
      final mapper = RemoteCommandMapper([
        command('POWER_TOGGLE'),
      ]);

      expect(mapper.resolve(RemoteAction.volumeUp), isNull);
      expect(mapper.resolve(RemoteAction.menu), isNull);
      expect(mapper.resolve(RemoteAction.powerOn), isNull);
    });

    test('combined play/pause commands do not map to discrete actions', () {
      final mapper = RemoteCommandMapper([
        command('PLAY_PAUSE'),
        command('KEY_SELECT_PLAY_PAUSE'),
        command('KEY_PLAY_PAUSE_ALT'),
      ]);

      expect(mapper.supports(RemoteAction.play), isFalse);
      expect(mapper.supports(RemoteAction.pause), isFalse);
      expect(mapper.supports(RemoteAction.playPause), isTrue);
    });

    test('discrete play and pause commands remain independent', () {
      final mapper = RemoteCommandMapper([
        command('KEY_PLAY'),
        command('KEY_PAUSE'),
      ]);

      expect(mapper.supports(RemoteAction.play), isTrue);
      expect(mapper.supports(RemoteAction.pause), isTrue);
      expect(mapper.supports(RemoteAction.playPause), isFalse);
    });

    test('timer toggle is not exposed as separate on and off actions', () {
      final mapper = RemoteCommandMapper([
        command('TIMER ON/OFF'),
      ]);

      expect(mapper.supports(RemoteAction.timerOn), isFalse);
      expect(mapper.supports(RemoteAction.timerOff), isFalse);
      expect(mapper.supports(RemoteAction.timerToggle), isTrue);
    });

    test('generic timer command is not treated as timer on', () {
      final mapper = RemoteCommandMapper([
        command('TIMER'),
      ]);

      expect(mapper.supports(RemoteAction.timerOn), isFalse);
      expect(mapper.supports(RemoteAction.timerOff), isFalse);
      expect(mapper.supports(RemoteAction.timer), isTrue);
    });

    test('maps TV aspect ratio and sleep aliases', () {
      final mapper = RemoteCommandMapper([
        command('WIDE_MODE'),
        command('KEY_SLEEP'),
      ]);

      expect(
        mapper.resolve(RemoteAction.aspectRatio)?.functionName,
        'WIDE_MODE',
      );
      expect(
        mapper.resolve(RemoteAction.sleep)?.functionName,
        'KEY_SLEEP',
      );
    });

    test('keeps picture mute separate from audio mute', () {
      final mapper = RemoteCommandMapper([
        command('AUDIO_MUTE'),
        command('PICTURE_MUTE'),
      ]);

      expect(
        mapper.resolve(RemoteAction.mute)?.functionName,
        'AUDIO_MUTE',
      );
      expect(
        mapper.resolve(RemoteAction.pictureMute)?.functionName,
        'PICTURE_MUTE',
      );
    });

    test('maps projector-specific controls independently', () {
      final mapper = RemoteCommandMapper([
        command('FREEZE'),
        command('BLANK_SCREEN'),
        command('AUTO_ADJUST'),
        command('ZOOM_IN'),
        command('FOCUS_NEAR'),
      ]);

      expect(mapper.supports(RemoteAction.freeze), isTrue);
      expect(mapper.supports(RemoteAction.blankScreen), isTrue);
      expect(mapper.supports(RemoteAction.autoAdjust), isTrue);
      expect(mapper.supports(RemoteAction.zoomIn), isTrue);
      expect(mapper.supports(RemoteAction.focusNear), isTrue);

      expect(mapper.supports(RemoteAction.play), isFalse);
      expect(mapper.supports(RemoteAction.rewind), isFalse);
    });
  });
}
