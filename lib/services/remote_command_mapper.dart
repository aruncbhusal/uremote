
import '../models/ir_command.dart';

enum RemoteAction {
  power,
  powerOn,
  powerOff,

  volumeUp,
  volumeDown,
  mute,

  channelUp,
  channelDown,

  menu,
  select,
  back,
  exit,
  home,

  up,
  down,
  left,
  right,

  source,
  info,
  guide,

  play,
  pause,
  playPause,
  stop,
  rewind,
  forward,

  temperatureUp,
  temperatureDown,
  mode,
  fanSpeed,
  swing,
  timerOn,
  timerOff,
  timerToggle,
  timer,
  sleep,

  freeze,
  aspectRatio,
  brightnessUp,
  brightnessDown,
  contrastUp,
  contrastDown,
  zoomIn,
  zoomOut,
  focusNear,
  focusFar,
  autoAdjust,
  blankScreen,
}

class RemoteCommandMapper {
  static const Map<RemoteAction, List<String>> _aliases = {
    RemoteAction.power: [
      'POWER_TOGGLE',
      'POWER',
      'KEY_POWER',
      'POWER_TOGGLE_PROJ',
      'POWER_TOGGLE_MONITOR',
      'ON/OFF',
    ],
    RemoteAction.powerOn: [
      'POWER_ON',
    ],
    RemoteAction.powerOff: [
      'POWER_OFF',
    ],

    RemoteAction.volumeUp: [
      'VOLUME_UP',
      'KEY_VOLUME_UP',
      'KEY_VOLUMEUP',
      'KEY_UP_VOLUMEUP',
    ],
    RemoteAction.volumeDown: [
      'VOLUME_DOWN',
      'KEY_VOLUME_DOWN',
      'KEY_VOLUMEDOWN',
      'KEY_DOWN_VOLUMEDOWN',
    ],
    RemoteAction.mute: [
      'KEY_MUTE',
      'MUTE',
      'AUDIO_MUTE',
      'SOUND_MUTE',
      'MUTE_AUDIO',
      'KEY_MUTE_ALT',
    ],

    RemoteAction.channelUp: [
      'CHANNEL_UP',
      'KEY_CHANNEL_UP',
      'KEY_CHANNELUP',
    ],
    RemoteAction.channelDown: [
      'CHANNEL_DOWN',
      'KEY_CHANNEL_DOWN',
      'KEY_CHANNELDOWN',
    ],

    RemoteAction.menu: [
      'KEY_MENU',
      'MENU',
      'KEY_MENU_PROJ',
      'KEY_MENU_MONITOR',
    ],
    RemoteAction.select: [
      'KEY_OK',
      'KEY_ENTER',
      'KEY_SELECT',
      'CURSOR_ENTER',
    ],
    RemoteAction.back: [
      'KEY_BACK',
      'KEY_RETURN',
      'BACK_RETURN',
      'KEY_ESC',
    ],
    RemoteAction.exit: [
      'KEY_EXIT',
      'EXIT',
    ],
    RemoteAction.home: [
      'KEY_HOME',
      'KEY_SMART_HUB',
    ],

    RemoteAction.up: [
      'CURSOR_UP',
      'KEY_UP',
    ],
    RemoteAction.down: [
      'CURSOR_DOWN',
      'KEY_DOWN',
    ],
    RemoteAction.left: [
      'CURSOR_LEFT',
      'KEY_LEFT',
    ],
    RemoteAction.right: [
      'CURSOR_RIGHT',
      'KEY_RIGHT',
    ],

    RemoteAction.source: [
      'INPUT_SOURCE',
      'INPUT_CYCLE',
      'INPUT_SELECT',
      'INPUT',
      'KEY_INPUT',
      'KEY_TV_AV',
    ],
    RemoteAction.info: [
      'KEY_INFO',
      'INFO',
      'INFO_DISPLAY',
      'KEY_DISPLAY',
    ],
    RemoteAction.guide: [
      'KEY_GUIDE',
      'GUIDE',
    ],

    RemoteAction.play: [
      'KEY_PLAY',
      'PLAY',
    ],
    RemoteAction.pause: [
      'KEY_PAUSE',
    ],
    RemoteAction.playPause: [
      'PLAY_PAUSE',
      'KEY_SELECT_PLAY_PAUSE',
      'KEY_PLAY_PAUSE_ALT',
    ],
    RemoteAction.stop: [
      'KEY_STOP',
      'STOP',
    ],
    RemoteAction.rewind: [
      'KEY_REWIND',
      'REWIND',
      'KEY_LEFT_REWIND',
    ],
    RemoteAction.forward: [
      'KEY_FORWARD',
      'FORWARD',
      'KEY_RIGHT_FORWARD',
    ],

    RemoteAction.temperatureUp: [
      'TEMP +',
      'TEMP/TIME +',
      'TEMP_PLUS',
      'TEMPERATURE_UP',
    ],
    RemoteAction.temperatureDown: [
      'TEMP -',
      'TEMP/TIME -',
      'TEMP_MINUS',
      'TEMPERATURE_DOWN',
    ],
    RemoteAction.mode: [
      'MODE',
      'COOL',
    ],
    RemoteAction.fanSpeed: [
      'FAN SPEED',
      'FAN_SPEED',
      'FAN',
    ],
    RemoteAction.swing: [
      'AIR SWING',
      'AIR_SWING',
      'SWING',
    ],
    RemoteAction.timerOn: [
      'TIMER START',
      'TIMER ON',
    ],
    RemoteAction.timerOff: [
      'TIMER STOP',
      'TIMER OFF',
    ],
    RemoteAction.timerToggle: [
      'TIMER ON/OFF',
    ],
    RemoteAction.timer: [
      'TIMER',
    ],
    RemoteAction.sleep: [
      'SLEEP',
      'SLEEP_TIMER',
    ],

    RemoteAction.freeze: [
      'KEY_FREEZE',
      'FREEZE',
    ],
    RemoteAction.aspectRatio: [
      'ASPECT_RATIO',
      'ASPECT_16_9',
      'ASPECT_4_3',
      'ASPECT_NATIVE',
    ],
    RemoteAction.brightnessUp: [
      'BRIGHTNESS_UP',
      'BRIGHT_UP',
    ],
    RemoteAction.brightnessDown: [
      'BRIGHTNESS_DOWN',
      'BRIGHT_DOWN',
    ],
    RemoteAction.contrastUp: [
      'CONTRAST_UP',
    ],
    RemoteAction.contrastDown: [
      'CONTRAST_DOWN',
    ],
    RemoteAction.zoomIn: [
      'ZOOM_IN',
      'ZOOM_PLUS',
    ],
    RemoteAction.zoomOut: [
      'ZOOM_OUT',
      'ZOOM_MINUS',
    ],
    RemoteAction.focusNear: [
      'FOCUS_NEAR',
    ],
    RemoteAction.focusFar: [
      'FOCUS_FAR',
    ],
    RemoteAction.autoAdjust: [
      'AUTO_ADJUST',
      'AUTO_IMAGE',
      'RESYNC',
      'SOURCE_SEARCH',
    ],
    RemoteAction.blankScreen: [
      'BLANK_SCREEN',
      'ECO_BLANK',
      'PIC_HIDE',
    ],
  };

  final Map<RemoteAction, IrCommand> _commands = {};

  RemoteCommandMapper(List<IrCommand> commands) {
    final indexed = <String, IrCommand>{};

    for (final command in commands) {
      indexed.putIfAbsent(
        _normalize(command.functionName),
        () => command,
      );
    }

    for (final entry in _aliases.entries) {
      for (final alias in entry.value) {
        final command = indexed[_normalize(alias)];

        if (command != null) {
          _commands[entry.key] = command;
          break;
        }
      }
    }
  }

  static String _normalize(String value) {
    return value
        .trim()
        .toUpperCase()
        .replaceAll('+', ' PLUS ')
        .replaceAll('-', ' MINUS ')
        .replaceAll('/', ' ')
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  IrCommand? resolve(RemoteAction action) {
    return _commands[action];
  }

  bool supports(RemoteAction action) {
    return _commands.containsKey(action);
  }

  Map<RemoteAction, IrCommand> get availableCommands {
    return Map.unmodifiable(_commands);
  }
}
