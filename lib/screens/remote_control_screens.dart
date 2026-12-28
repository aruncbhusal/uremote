import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models/device_profile.dart';
import '../models/ir_command.dart';
import '../repositories/device_repository.dart';
import '../services/ir_command_sender.dart';
import '../services/remote_command_mapper.dart';

mixin _IrRemoteActionHandler<T extends StatefulWidget> on State<T> {
  RemoteCommandMapper get actionMapper;
  IrCommandSender get actionSender;

  bool _isSending = false;

  Future<void> _handleAction(RemoteAction action) async {
    if (_isSending) return;

    final command = actionMapper.resolve(action);

    if (command == null) {
      _showMessage('This command is not available for this device.');
      return;
    }

    _isSending = true;

    try {
      await actionSender.send(command);
    } on PlatformException catch (error) {
      if (!mounted) return;

      final message = switch (error.code) {
        'IR_EMITTER_UNAVAILABLE' => 'No usable IR emitter is available.',
        'UNSUPPORTED_IR_FREQUENCY' =>
          'This device does not support the required IR frequency.',
        'IR_TRANSMISSION_NOT_CONFIRMED' =>
          'Android could not confirm the transmission.',
        _ => 'Could not send the command. Please try again.',
      };

      _showMessage(message);
    } on UnsupportedError {
      if (!mounted) return;
      _showMessage('This command uses an unsupported IR protocol.');
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not send the command. Please try again.');
    } finally {
      _isSending = false;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _toggleFavorite(DeviceProfile profile) async {
    try {
      await favoriteDevices.toggleFavorite(profile);

      if (!mounted) return;

      setState(() {});
    } catch (error) {
      _showMessage('Could not update favorites. Please try again.');
    }
  }
}

class DeviceControl extends StatelessWidget {
  final DeviceProfile profile;
  final IrCommandSender sender;

  DeviceControl({
    required this.profile,
    IrCommandSender? sender,
    super.key,
  }) : sender = sender ?? IrCommandSender();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<IrCommand>>(
      future: DeviceRepository.instance.getCommands(profile),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(profile.displayName)),
            body: Center(
              child: Text('Failed to load commands: ${snapshot.error}'),
            ),
          );
        }

        final commands = snapshot.data;

        if (commands == null || commands.isEmpty) {
          return const Scaffold(
            body: Center(child: Text('No commands found for this profile.')),
          );
        }

        final mapper = RemoteCommandMapper(commands);

        switch (profile.category) {
          case 'TV':
            return TVControlScreen(
              profile: profile,
              mapper: mapper,
              sender: sender,
            );

          case 'Air Conditioner':
            return AirConditionerControlScreen(
              profile: profile,
              mapper: mapper,
              sender: sender,
            );

          case 'Projector':
            return ProjectorControlScreen(
              profile: profile,
              mapper: mapper,
              sender: sender,
            );

          default:
            return Scaffold(
              body: Center(
                child: Text('Unsupported category: ${profile.category}'),
              ),
            );
        }
      },
    );
  }
}

class TVControlScreen extends StatefulWidget {
  final DeviceProfile profile;
  final RemoteCommandMapper mapper;
  final IrCommandSender sender;

  const TVControlScreen({
    required this.profile,
    required this.mapper,
    required this.sender,
    super.key,
  });

  @override
  State<TVControlScreen> createState() => _TVControlScreenState();
}

class _TVControlScreenState extends State<TVControlScreen>
    with _IrRemoteActionHandler<TVControlScreen> {
  @override
  RemoteCommandMapper get actionMapper => widget.mapper;

  @override
  IrCommandSender get actionSender => widget.sender;

  String get deviceBrandCombo =>
      '${widget.profile.category} - ${widget.profile.brand}';

  @override
  Widget build(BuildContext context) {
    const double circularButtonSize = 64.0;
    const double capsuleButtonWidth = 80.0;
    const double capsuleButtonHeight = 160.0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222), // Set AppBar color
        iconTheme:
            const IconThemeData(color: Colors.white), // Set back button color
        title: Text(
          'Control $deviceBrandCombo', // Display deviceName and brand in title
          style: const TextStyle(color: Colors.white), // Set AppBar text color
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              favoriteDevices.isFavorite(widget.profile)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: favoriteDevices.isFavorite(widget.profile)
                  ? Colors.red
                  : Colors.white,
            ),
            onPressed: () => _toggleFavorite(widget.profile),
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF222222),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildPowerControls(
                        widget.mapper,
                        circularButtonSize,
                        Colors.red,
                        _handleAction,
                      ),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.mute,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Mute',
                          Icons.volume_off,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.mute),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20.0),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildCapabilityCapsule(
                      mapper: widget.mapper,
                      width: capsuleButtonWidth,
                      height: capsuleButtonHeight,
                      label1: 'Volume Up',
                      icon1: Icons.volume_up,
                      action1: RemoteAction.volumeUp,
                      label2: 'Volume Down',
                      icon2: Icons.volume_down,
                      action2: RemoteAction.volumeDown,
                      color: Colors.white,
                      onAction: _handleAction,
                    ),
                    if ([
                      RemoteAction.up,
                      RemoteAction.down,
                      RemoteAction.left,
                      RemoteAction.right,
                      RemoteAction.select,
                    ].any(widget.mapper.supports)) ...[
                      const SizedBox(width: 20.0),
                      _buildConcentricCircleButton(
                        140.0,
                        Colors.white,
                        onUp: widget.mapper.supports(RemoteAction.up)
                            ? () => _handleAction(RemoteAction.up)
                            : null,
                        onDown: widget.mapper.supports(RemoteAction.down)
                            ? () => _handleAction(RemoteAction.down)
                            : null,
                        onLeft: widget.mapper.supports(RemoteAction.left)
                            ? () => _handleAction(RemoteAction.left)
                            : null,
                        onRight: widget.mapper.supports(RemoteAction.right)
                            ? () => _handleAction(RemoteAction.right)
                            : null,
                        onSelect: widget.mapper.supports(RemoteAction.select)
                            ? () => _handleAction(RemoteAction.select)
                            : null,
                      ),
                      const SizedBox(width: 20.0),
                    ],
                    _buildCapabilityCapsule(
                      mapper: widget.mapper,
                      width: capsuleButtonWidth,
                      height: capsuleButtonHeight,
                      label1: 'Channel Up',
                      icon1: Icons.arrow_upward,
                      action1: RemoteAction.channelUp,
                      label2: 'Channel Down',
                      icon2: Icons.arrow_downward,
                      action2: RemoteAction.channelDown,
                      color: Colors.white,
                      onAction: _handleAction,
                    ),
                  ],
                ),
                const SizedBox(height: 20.0),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.back,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Back',
                          Icons.keyboard_backspace_rounded,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.back),
                        ),
                      ),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.source,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Source',
                          Icons.screen_share_rounded,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.source),
                        ),
                      ),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.menu,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Menu',
                          Icons.menu,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.menu),
                        ),
                      ),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.home,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Home',
                          Icons.home_filled,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.home),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _buildOptionalActionControls(
                  widget.mapper,
                  [
                    RemoteAction.info,
                    RemoteAction.guide,
                    RemoteAction.exit,
                    RemoteAction.sleep,
                    RemoteAction.aspectRatio,
                    RemoteAction.play,
                    RemoteAction.pause,
                    RemoteAction.playPause,
                    RemoteAction.stop,
                    RemoteAction.rewind,
                    RemoteAction.forward,
                  ],
                  _handleAction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AirConditionerControlScreen extends StatefulWidget {
  final DeviceProfile profile;
  final RemoteCommandMapper mapper;
  final IrCommandSender sender;

  const AirConditionerControlScreen({
    required this.profile,
    required this.mapper,
    required this.sender,
    super.key,
  });

  @override
  State<AirConditionerControlScreen> createState() =>
      _AirConditionerControlScreenState();
}

class _AirConditionerControlScreenState
    extends State<AirConditionerControlScreen>
    with _IrRemoteActionHandler<AirConditionerControlScreen> {
  @override
  RemoteCommandMapper get actionMapper => widget.mapper;

  @override
  IrCommandSender get actionSender => widget.sender;

  String get deviceBrandCombo =>
      '${widget.profile.category} - ${widget.profile.brand}';

  @override
  Widget build(BuildContext context) {
    final double buttonWidth = (MediaQuery.of(context).size.width - 60) / 3;
    const double buttonHeight = 50.0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: Text(
          'Control $deviceBrandCombo',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              favoriteDevices.isFavorite(widget.profile)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: favoriteDevices.isFavorite(widget.profile)
                  ? Colors.red
                  : Colors.white,
            ),
            onPressed: () => _toggleFavorite(widget.profile),
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF222222),
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const SizedBox(height: 20.0),

              // Power
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildPowerControls(
                    widget.mapper,
                    buttonWidth / 2,
                    Colors.red,
                    _handleAction,
                  ),
                ],
              ),

              const SizedBox(height: 20.0),

              // Mode, Set, Temperature, Fan and OK
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.mode,
                        button: _buildCircularButton(
                          buttonWidth / 2,
                          'Mode',
                          Icons.ac_unit,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.mode),
                        ),
                      ),
                      const SizedBox(height: 8.0),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.select,
                        button: _buildCircularButton(
                          buttonWidth / 2,
                          'Set',
                          Icons.settings,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.select),
                        ),
                      ),
                    ],
                  ),
                  _buildCapabilityCapsule(
                    mapper: widget.mapper,
                    width: buttonWidth / 2 + 20.0,
                    height: buttonHeight * 4,
                    label1: 'Temperature Up',
                    icon1: Icons.arrow_drop_up,
                    action1: RemoteAction.temperatureUp,
                    label2: 'Temperature Down',
                    icon2: Icons.arrow_drop_down,
                    action2: RemoteAction.temperatureDown,
                    color: Colors.white,
                    onAction: _handleAction,
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.fanSpeed,
                        button: _buildCircularButton(
                          buttonWidth / 2,
                          'Fan',
                          Icons.air,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.fanSpeed),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 20.0),

              // Timer controls
              _buildTimerControls(
                widget.mapper,
                buttonWidth,
                buttonHeight,
                _handleAction,
              ),

              const SizedBox(height: 20.0),

              // Swing controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildActionButton(
                    mapper: widget.mapper,
                    action: RemoteAction.swing,
                    button: _buildRoundedRectangularButton(
                      buttonWidth * 1.5,
                      buttonHeight,
                      'Swing',
                      Icons.compare_arrows_sharp,
                      Colors.white,
                      onPressed: () => _handleAction(RemoteAction.swing),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildOptionalActionControls(
                widget.mapper,
                [RemoteAction.sleep],
                _handleAction,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProjectorControlScreen extends StatefulWidget {
  final DeviceProfile profile;
  final RemoteCommandMapper mapper;
  final IrCommandSender sender;

  const ProjectorControlScreen({
    required this.profile,
    required this.mapper,
    required this.sender,
    super.key,
  });

  @override
  State<ProjectorControlScreen> createState() => _ProjectorControlScreenState();
}

class _ProjectorControlScreenState extends State<ProjectorControlScreen>
    with _IrRemoteActionHandler<ProjectorControlScreen> {
  @override
  RemoteCommandMapper get actionMapper => widget.mapper;

  @override
  IrCommandSender get actionSender => widget.sender;

  String get deviceBrandCombo =>
      '${widget.profile.category} - ${widget.profile.brand}';

  @override
  Widget build(BuildContext context) {
    const double circularButtonSize = 64.0;
    const double capsuleButtonWidth = 80.0;
    const double capsuleButtonHeight = 160.0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Control $deviceBrandCombo',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              favoriteDevices.isFavorite(widget.profile)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: favoriteDevices.isFavorite(widget.profile)
                  ? Colors.red
                  : Colors.white,
            ),
            onPressed: () => _toggleFavorite(widget.profile),
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF222222),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                // Power, volume and navigation controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        _buildPowerControls(
                          widget.mapper,
                          circularButtonSize,
                          Colors.blue,
                          _handleAction,
                        ),
                        const SizedBox(height: 16),
                        _buildActionButton(
                          mapper: widget.mapper,
                          action: RemoteAction.mute,
                          button: _buildCircularButton(
                            circularButtonSize,
                            'Mute',
                            Icons.volume_off,
                            Colors.white,
                            onPressed: () => _handleAction(RemoteAction.mute),
                          ),
                        ),
                      ],
                    ),
                    _buildCapabilityCapsule(
                      mapper: widget.mapper,
                      width: capsuleButtonWidth,
                      height: capsuleButtonHeight,
                      label1: 'Volume Up',
                      icon1: Icons.volume_up,
                      action1: RemoteAction.volumeUp,
                      label2: 'Volume Down',
                      icon2: Icons.volume_down,
                      action2: RemoteAction.volumeDown,
                      color: Colors.white,
                      onAction: _handleAction,
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildActionButton(
                          mapper: widget.mapper,
                          action: RemoteAction.back,
                          button: _buildCircularButton(
                            circularButtonSize,
                            'Back',
                            Icons.keyboard_backspace_rounded,
                            Colors.white,
                            onPressed: () => _handleAction(RemoteAction.back),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildActionButton(
                          mapper: widget.mapper,
                          action: RemoteAction.home,
                          button: _buildCircularButton(
                            circularButtonSize,
                            'Home',
                            Icons.home_filled,
                            Colors.white,
                            onPressed: () => _handleAction(RemoteAction.home),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                if ([
                  RemoteAction.up,
                  RemoteAction.down,
                  RemoteAction.left,
                  RemoteAction.right,
                  RemoteAction.select,
                ].any(widget.mapper.supports)) ...[
                  const SizedBox(height: 20.0),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildConcentricCircleButton(
                        240.0,
                        Colors.white,
                        onUp: widget.mapper.supports(RemoteAction.up)
                            ? () => _handleAction(RemoteAction.up)
                            : null,
                        onDown: widget.mapper.supports(RemoteAction.down)
                            ? () => _handleAction(RemoteAction.down)
                            : null,
                        onLeft: widget.mapper.supports(RemoteAction.left)
                            ? () => _handleAction(RemoteAction.left)
                            : null,
                        onRight: widget.mapper.supports(RemoteAction.right)
                            ? () => _handleAction(RemoteAction.right)
                            : null,
                        onSelect: widget.mapper.supports(RemoteAction.select)
                            ? () => _handleAction(RemoteAction.select)
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20.0),
                ],

                // Menu and Source
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.menu,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Menu',
                          Icons.menu,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.menu),
                        ),
                      ),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.source,
                        button: _buildCircularButton(
                          circularButtonSize,
                          'Source',
                          Icons.electrical_services_rounded,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.source),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20.0),
                _buildOptionalActionControls(
                  widget.mapper,
                  [
                    RemoteAction.info,
                    RemoteAction.exit,
                    RemoteAction.freeze,
                    RemoteAction.aspectRatio,
                    RemoteAction.blankScreen,
                    RemoteAction.pictureMute,
                    RemoteAction.autoAdjust,
                    RemoteAction.zoomIn,
                    RemoteAction.zoomOut,
                    RemoteAction.focusNear,
                    RemoteAction.focusFar,
                    RemoteAction.brightnessUp,
                    RemoteAction.brightnessDown,
                    RemoteAction.contrastUp,
                    RemoteAction.contrastDown,
                  ],
                  _handleAction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buildOptionalActionControls(
  RemoteCommandMapper mapper,
  List<RemoteAction> actions,
  ValueChanged<RemoteAction> onAction,
) {
  final definitions = <RemoteAction, (String, IconData)>{
    RemoteAction.info: ('Info', Icons.info_outline),
    RemoteAction.guide: ('Guide', Icons.menu_book_outlined),
    RemoteAction.exit: ('Exit', Icons.exit_to_app),
    RemoteAction.sleep: ('Sleep', Icons.bedtime_outlined),
    RemoteAction.aspectRatio: ('Aspect', Icons.aspect_ratio),
    RemoteAction.play: ('Play', Icons.play_arrow),
    RemoteAction.pause: ('Pause', Icons.pause),
    RemoteAction.playPause: ('Play/Pause', Icons.play_arrow),
    RemoteAction.stop: ('Stop', Icons.stop),
    RemoteAction.rewind: ('Rewind', Icons.fast_rewind),
    RemoteAction.forward: ('Forward', Icons.fast_forward),
    RemoteAction.freeze: ('Freeze', Icons.pause_circle_outline),
    RemoteAction.blankScreen: ('Blank', Icons.tv_off_outlined),
    RemoteAction.autoAdjust: ('Auto Adjust', Icons.auto_fix_high),
    RemoteAction.zoomIn: ('Zoom In', Icons.zoom_in),
    RemoteAction.zoomOut: ('Zoom Out', Icons.zoom_out),
    RemoteAction.focusNear: ('Focus Near', Icons.center_focus_strong),
    RemoteAction.focusFar: ('Focus Far', Icons.center_focus_weak),
    RemoteAction.brightnessUp: ('Bright +', Icons.brightness_high),
    RemoteAction.brightnessDown: ('Bright -', Icons.brightness_low),
    RemoteAction.contrastUp: ('Contrast +', Icons.contrast),
    RemoteAction.contrastDown: ('Contrast -', Icons.contrast),
    RemoteAction.pictureMute: ('Picture Mute', Icons.visibility_off),
  };

  final supported = actions.where((action) => mapper.supports(action)).toList();

  if (supported.isEmpty) {
    return const SizedBox.shrink();
  }

  return Wrap(
    alignment: WrapAlignment.center,
    spacing: 10,
    runSpacing: 10,
    children: supported.map((action) {
      final definition = definitions[action]!;

      return _buildRoundedRectangularButton(
        105,
        48,
        definition.$1,
        definition.$2,
        Colors.white,
        onPressed: () => onAction(action),
      );
    }).toList(),
  );
}

Widget _buildTimerControls(
  RemoteCommandMapper mapper,
  double buttonWidth,
  double buttonHeight,
  ValueChanged<RemoteAction> onAction,
) {
  Widget timerButton(
    String label,
    IconData icon,
    RemoteAction action,
  ) {
    return _buildRoundedRectangularButton(
      buttonWidth * 1.5,
      buttonHeight,
      label,
      icon,
      Colors.white,
      onPressed: () => onAction(action),
    );
  }

  if (mapper.supports(RemoteAction.timerToggle)) {
    return timerButton(
      'Timer On/Off',
      Icons.timer,
      RemoteAction.timerToggle,
    );
  }

  if (mapper.supports(RemoteAction.timer)) {
    return timerButton(
      'Timer',
      Icons.timer,
      RemoteAction.timer,
    );
  }

  final controls = <Widget>[];

  if (mapper.supports(RemoteAction.timerOn)) {
    controls.add(
      timerButton('Timer On', Icons.timer, RemoteAction.timerOn),
    );
  }

  if (mapper.supports(RemoteAction.timerOff)) {
    if (controls.isNotEmpty) {
      controls.add(const SizedBox(width: 20));
    }

    controls.add(
      timerButton('Timer Off', Icons.timer_off, RemoteAction.timerOff),
    );
  }

  if (controls.isEmpty) {
    return const SizedBox.shrink();
  }

  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    children: controls,
  );
}

Widget _buildActionButton({
  required RemoteCommandMapper mapper,
  required RemoteAction action,
  required Widget button,
}) {
  return mapper.supports(action) ? button : const SizedBox.shrink();
}

Widget _buildPowerControls(
  RemoteCommandMapper mapper,
  double buttonSize,
  Color color,
  ValueChanged<RemoteAction> onAction,
) {
  if (mapper.supports(RemoteAction.power)) {
    return _buildCircularButton(
      buttonSize,
      'Power',
      Icons.power_settings_new,
      color,
      onPressed: () => onAction(RemoteAction.power),
    );
  }

  final hasPowerOn = mapper.supports(RemoteAction.powerOn);
  final hasPowerOff = mapper.supports(RemoteAction.powerOff);

  if (!hasPowerOn && !hasPowerOff) {
    return const SizedBox.shrink();
  }

  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (hasPowerOn)
        _buildCircularButton(
          buttonSize,
          'Power On',
          Icons.power_settings_new,
          color,
          onPressed: () => onAction(RemoteAction.powerOn),
        ),
      if (hasPowerOn && hasPowerOff) const SizedBox(height: 8),
      if (hasPowerOff)
        _buildCircularButton(
          buttonSize,
          'Power Off',
          Icons.power_settings_new,
          color,
          onPressed: () => onAction(RemoteAction.powerOff),
        ),
    ],
  );
}

Widget _buildCircularButton(
  double size,
  String label,
  IconData icon,
  Color color, {
  VoidCallback? onPressed,
}) {
  return Column(
    children: [
      SizedBox(
        width: size,
        height: size,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(8.0),
            shape: const CircleBorder(),
            backgroundColor: const Color(0xFF454545),
            foregroundColor: color,
          ),
          child: Icon(icon, size: 32.0, color: color),
        ),
      ),
      const SizedBox(height: 4.0),
      Text(label, style: TextStyle(color: color)),
    ],
  );
}

Widget _buildCapabilityCapsule({
  required RemoteCommandMapper mapper,
  required double width,
  required double height,
  required String label1,
  required IconData icon1,
  required RemoteAction action1,
  required String label2,
  required IconData icon2,
  required RemoteAction action2,
  required Color color,
  required ValueChanged<RemoteAction> onAction,
}) {
  final hasFirst = mapper.supports(action1);
  final hasSecond = mapper.supports(action2);

  if (!hasFirst && !hasSecond) {
    return const SizedBox.shrink();
  }

  if (hasFirst && hasSecond) {
    return _buildCapsuleButton(
      width,
      height,
      label1,
      icon1,
      label2,
      icon2,
      color,
      onPressed1: () => onAction(action1),
      onPressed2: () => onAction(action2),
    );
  }

  final action = hasFirst ? action1 : action2;
  final label = hasFirst ? label1 : label2;
  final icon = hasFirst ? icon1 : icon2;

  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: width,
        height: height,
        child: ElevatedButton(
          onPressed: () => onAction(action),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(8.0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30.0),
            ),
            backgroundColor: const Color(0xFF454545),
            foregroundColor: color,
          ),
          child: Icon(icon, size: 32.0, color: color),
        ),
      ),
      const SizedBox(height: 4.0),
      Text(label, style: TextStyle(color: color)),
    ],
  );
}

Widget _buildCapsuleButton(
  double width,
  double height,
  String label1,
  IconData icon1,
  String label2,
  IconData icon2,
  Color color, {
  VoidCallback? onPressed1,
  VoidCallback? onPressed2,
}) {
  return Column(
    children: [
      Text(label1, style: TextStyle(color: color)),
      const SizedBox(height: 4),
      SizedBox(
        width: width,
        height: height / 2,
        child: ElevatedButton(
          onPressed: onPressed1,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(8.0),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(30.0),
              ),
            ),
            backgroundColor: const Color(0xFF454545),
            foregroundColor: color,
          ),
          child: Icon(icon1, size: 32.0, color: color),
        ),
      ),
      SizedBox(
        width: width,
        height: height / 2,
        child: ElevatedButton(
          onPressed: onPressed2,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(8.0),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(30.0),
              ),
            ),
            backgroundColor: const Color(0xFF454545),
            foregroundColor: color,
          ),
          child: Icon(icon2, size: 32.0, color: color),
        ),
      ),
      const SizedBox(height: 4.0),
      Text(label2, style: TextStyle(color: color)),
    ],
  );
}

Widget _buildConcentricCircleButton(
  double size,
  Color color, {
  VoidCallback? onUp,
  VoidCallback? onDown,
  VoidCallback? onLeft,
  VoidCallback? onRight,
  VoidCallback? onSelect,
}) {
  return Column(
    children: [
      Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF454545),
            ),
          ),
          Positioned(
            top: 0,
            child: _buildArrowButton(
              Icons.arrow_drop_up,
              color,
              onUp,
            ),
          ),
          Positioned(
            bottom: 0,
            child: _buildArrowButton(
              Icons.arrow_drop_down,
              color,
              onDown,
            ),
          ),
          Positioned(
            left: 0,
            child: _buildArrowButton(
              Icons.arrow_left,
              color,
              onLeft,
            ),
          ),
          Positioned(
            right: 0,
            child: _buildArrowButton(
              Icons.arrow_right,
              color,
              onRight,
            ),
          ),
          SizedBox(
            width: size / 2,
            height: size / 2,
            child: ElevatedButton(
              onPressed: onSelect,
              style: ElevatedButton.styleFrom(
                shape: const CircleBorder(),
                padding: const EdgeInsets.all(8.0),
                backgroundColor: const Color(0xFF333333),
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'OK',
                style: TextStyle(fontSize: 18.0),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4.0),
    ],
  );
}

Widget _buildArrowButton(
  IconData icon,
  Color color,
  VoidCallback? onPressed,
) {
  return SizedBox(
    width: 48.0,
    height: 48.0,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.all(8.0),
        shape: const CircleBorder(),
        backgroundColor: const Color(0xFF454545),
        foregroundColor: color,
      ),
      child: Icon(icon, size: 24.0, color: color),
    ),
  );
}

Widget _buildRoundedRectangularButton(
  double btnWidth,
  double btnHeight,
  String label,
  IconData icon,
  Color color, {
  VoidCallback? onPressed,
}) {
  return SizedBox(
    width: btnWidth,
    height: btnHeight,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.all(8.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24.0),
        ),
        backgroundColor: const Color(0xFF454545),
        foregroundColor: color,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8.0),
          Text(
            label,
            style: TextStyle(fontSize: 14.0, color: color),
          ),
        ],
      ),
    ),
  );
}
