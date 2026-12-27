import 'models/device_profile.dart';
import 'models/ir_command.dart';
import 'repositories/device_repository.dart';
import 'services/remote_command_mapper.dart';
import 'services/ir_diagnostic_service.dart';
import 'services/ir_hardware_service.dart';
import 'services/ir_command_sender.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const URemoteApp());
}

class URemoteApp extends StatelessWidget {

  const URemoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'U-Remote App',
      theme: ThemeData(
        primarySwatch: Colors.red,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final double buttonSize = (
      MediaQuery.of(context).size.width / 2 - 24
    ).clamp(120.0, 180.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: const Center(
          child: Text(
            'U-Remote App',
            style: TextStyle(color: Colors.white),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'IR Diagnostics',
            icon: const Icon(
              Icons.bug_report_outlined,
              color: Colors.white,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const IrDiagnosticsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Container(
      color: const Color(0xFF222222),
      child: SingleChildScrollView(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: ElevatedButton(
                  onPressed: () { // Navigate to the My Devices screen
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => MyDevicesScreen(myDevices: MyDevicesManager().myDevices),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    backgroundColor: const Color(0xFF454545), // Background color of the button
                    foregroundColor: Colors.white, // Text color
                    minimumSize: const Size(double.infinity, 50), // Button spans full width
                  ),
                  child: const Text(
                    'My Devices',
                    style: TextStyle(fontSize: 18.0),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Wrap(
                  spacing: 10.0,
                  runSpacing: 10.0,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    _buildSquareButton(context, buttonSize, 'TV', Icons.tv, Colors.white),
                    _buildSquareButton(context, buttonSize, 'Air Conditioner', Icons.ac_unit, Colors.white),
                    _buildSquareButton(context, buttonSize, 'Projector', Icons.videocam, Colors.white),
                    _buildSquareButton(context, buttonSize, 'Coming Soon...', Icons.more_horiz, Colors.white),
                  ],
                ),
              ),
              const SizedBox(height: 10.0), // Add spacing between the Wrap and the new button
              _buildSquareButton(context, buttonSize - 24, 'Add your own device', Icons.add, Colors.white),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildSquareButton(BuildContext context, double size, String label, IconData icon, Color color) {
    return SizedBox(
      width: size,
      height: size,
      child: ElevatedButton(
        onPressed: () {
          if (label != 'Coming Soon...' && label != 'Add your own device') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => BrandScreen(deviceName: label)),
            );
          } else if (label == 'Add your own device') {
            // Handle add your own device action
          }
        },
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.all(8.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
          backgroundColor: const Color(0xFF454545), // Background color of the button
          foregroundColor: color, // Text and icon color
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 48.0, color: color),
            const SizedBox(height: 8.0),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
      ),
    );
  }
}


class IrDiagnosticsScreen extends StatefulWidget {
  const IrDiagnosticsScreen({super.key});

  @override
  State<IrDiagnosticsScreen> createState() =>
      _IrDiagnosticsScreenState();
}

class _IrDiagnosticsScreenState extends State<IrDiagnosticsScreen> {
  final IrDiagnosticService _diagnosticService =
      IrDiagnosticService();

  final IrHardwareService _hardwareService =
      IrHardwareService();

  late Future<IrHardwareCapabilities> _capabilitiesFuture;

  bool _isTransmitting = false;
  IrTransmissionDiagnosticResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _capabilitiesFuture = _hardwareService.getCapabilities();
  }

  Future<void> _transmitTestCommand() async {
    setState(() {
      _isTransmitting = true;
      _result = null;
      _error = null;
    });

    try {
      final result =
          await _diagnosticService.transmitProjectorPowerToggle();

      if (!mounted) return;

      setState(() {
        _result = result;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isTransmitting = false;
        });
      }
    }
  }

  Widget _buildResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapabilitiesSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF303030),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Hardware Capabilities',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<IrHardwareCapabilities>(
            future: _capabilitiesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Detecting IR hardware...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                );
              }

              if (snapshot.hasError) {
                return SelectableText(
                  'Hardware detection failed:\n${snapshot.error}',
                  style: const TextStyle(
                    color: Colors.redAccent,
                  ),
                );
              }

              if (!snapshot.hasData) {
                return const Text(
                  'No hardware information returned.',
                  style: TextStyle(color: Colors.white70),
                );
              }

              final capabilities = snapshot.data!;

              final emitterStatus = !capabilities.serviceAvailable
                  ? 'Unknown (service unavailable)'
                  : capabilities.hasIrEmitter
                      ? 'Detected'
                      : 'Not detected';

              final frequencyRanges =
                  capabilities.carrierFrequencyRanges;

              final frequencyText =
                  !capabilities.serviceAvailable
                      ? 'Unavailable'
                      : frequencyRanges.isEmpty
                          ? 'None reported'
                          : frequencyRanges
                              .map(
                                (range) =>
                                    '${range.minFrequency}–'
                                    '${range.maxFrequency} Hz',
                              )
                              .join(', ');

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildResultRow(
                    'IR service',
                    capabilities.serviceAvailable
                        ? 'Available'
                        : 'Unavailable',
                  ),
                  _buildResultRow(
                    'IR emitter',
                    emitterStatus,
                  ),
                  _buildResultRow(
                    'Carrier ranges',
                    frequencyText,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: const Text(
          'IR Diagnostics',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFF222222),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCapabilitiesSection(),

            const SizedBox(height: 24),

            const Text(
              'IR Transmission Test',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'This test loads the InFocus projector profile, '
              'encodes its POWER_TOGGLE command, and attempts '
              'to transmit the resulting IR signal.',
              style: TextStyle(color: Colors.white70),
            ),

            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed:
                  _isTransmitting ? null : _transmitTestCommand,
              icon: _isTransmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.wifi_tethering),
              label: Text(
                _isTransmitting
                    ? 'Transmitting...'
                    : 'Transmit test command',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF454545),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),

            if (_result != null) ...[
              const SizedBox(height: 28),

              const Text(
                'Transmission Result',
                style: TextStyle(
                  color: Colors.greenAccent,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              _buildResultRow(
                'Command',
                _result!.commandName,
              ),
              _buildResultRow(
                'Protocol',
                _result!.protocol,
              ),
              _buildResultRow(
                'Requested frequency',
                '${_result!.requestedFrequency} Hz',
              ),
              _buildResultRow(
                'Transmitted frequency',
                '${_result!.transmittedFrequency} Hz',
              ),
              _buildResultRow(
                'Pattern length',
                '${_result!.patternLength} timings',
              ),
              _buildResultRow(
                'Signal duration',
                '${_result!.totalDuration} µs',
              ),

              const SizedBox(height: 12),

              const Text(
                'Android accepted the transmission request. '
                'Actual appliance response has not been verified.',
                style: TextStyle(color: Colors.white70),
              ),
            ],

            if (_error != null) ...[
              const SizedBox(height: 28),

              const Text(
                'Transmission Failed',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              SelectableText(
                _error!,
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class BrandScreen extends StatelessWidget {
  final String deviceName;

  const BrandScreen({
    super.key,
    required this.deviceName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: const Text(
          'Select Brand',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFF222222),
      body: FutureBuilder<List<String>>(
        future: DeviceRepository.instance.getBrands(deviceName),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Failed to load brands:\n${snapshot.error}',
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
            );
          }

          final brands = snapshot.data ?? [];

          if (brands.isEmpty) {
            return const Center(
              child: Text(
                'No brands available.',
                style: TextStyle(color: Colors.white),
              ),
            );
          }

          return ListView.builder(
            itemCount: brands.length,
            itemBuilder: (context, index) {
              final brand = brands[index];

              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 16,
                ),
                child: ElevatedButton(
                  onPressed: () async {
                    try {
                      final profiles =
                          await DeviceRepository.instance.getProfiles(
                        deviceName,
                        brand,
                      );

                      if (!context.mounted) return;

                      if (profiles.length == 1) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DeviceControl(
                              profile: profiles.first,
                            ),
                          ),
                        );
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfileScreen(
                              profiles: profiles,
                            ),
                          ),
                        );
                      }
                    } catch (error) {
                      if (!context.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Could not load profiles: $error'),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF454545),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    brand,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  final List<DeviceProfile> profiles;

  const ProfileScreen({
    super.key,
    required this.profiles,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: const Text(
          'Select Profile',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFF222222),
      body: ListView.builder(
        itemCount: profiles.length,
        itemBuilder: (context, index) {
          final profile = profiles[index];

          return Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 8,
              horizontal: 16,
            ),
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DeviceControl(
                      profile: profile,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF454545),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
              child: Text(
                profile.displayName,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          );
        },
      ),
    );
  }
}

class CommandListScreen extends StatelessWidget {
  final DeviceProfile profile;

  const CommandListScreen({
    super.key,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: Text(
          '${profile.brand} Commands',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFF222222),
      body: FutureBuilder<List<IrCommand>>(
        future: DeviceRepository.instance.getCommands(profile),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Failed to load commands:\n${snapshot.error}',
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final commands = snapshot.data ?? [];

          return ListView.builder(
            itemCount: commands.length,
            itemBuilder: (context, index) {
              final command = commands[index];

              return ListTile(
                title: Text(
                  command.functionName,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  '${command.protocol} | '
                  'Device: ${command.device} | '
                  'Subdevice: ${command.subdevice} | '
                  'Function: ${command.function}',
                  style: const TextStyle(color: Colors.white70),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class MyDevicesScreen extends StatelessWidget {
  final List<String> myDevices;

  const MyDevicesScreen({required this.myDevices, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Devices'),
        backgroundColor: const Color(0xFF222222),
      ),
      body: ListView.builder(
        itemCount: myDevices.length,
        itemBuilder: (context, index) {
          return ListTile(
            title: Text(
              myDevices[index],
              style: const TextStyle(color: Colors.white),
            ),
            onTap: () async {
              final parts = myDevices[index].split(' - ');

              if (parts.length != 2) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid saved device entry.')),
                );
                return;
              }

              final deviceType = parts[0];
              final brand = parts[1];

              try {
                final profiles = await DeviceRepository.instance.getProfiles(
                  deviceType,
                  brand,
                );

                if (!context.mounted) return;

                if (profiles.length == 1) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DeviceControl(profile: profiles.first),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(profiles: profiles),
                    ),
                  );
                }
              } catch (error) {
                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not open device: $error')),
                );
              }
            },
          );
        },
      ),
      backgroundColor: const Color(0xFF222222),
    );
  }
}

class MyDevicesManager {
  static final MyDevicesManager _instance = MyDevicesManager._internal();

  factory MyDevicesManager() {
    return _instance;
  }

  MyDevicesManager._internal();

  List<String> myDevices = [];

  bool isFavorite(String device) {
    return myDevices.contains(device);
  }

  void toggleFavorite(String device) {
    if (isFavorite(device)) {
      myDevices.remove(device);
    } else {
      myDevices.add(device);
    }
  }
}

mixin _IrRemoteActionHandler<T extends StatefulWidget> on State<T> {
  RemoteCommandMapper get actionMapper;
  IrCommandSender get actionSender;

  bool _isSending = false;

  Future<void> _handleAction(RemoteAction action) async {
    if (_isSending) return;

    final command = actionMapper.resolve(action);

    if (command == null) {
      _showMessage('Unsupported command: ${action.name}');
      return;
    }

    setState(() {
      _isSending = true;
    });

    _showMessage('Sending ${command.functionName}...');

    try {
      final result = await actionSender.send(command);

      if (!mounted) return;

      _showMessage(
        'Android accepted ${result.commandName} '
        'at ${result.transmittedFrequency} Hz.',
      );
    } on PlatformException catch (error) {
      if (!mounted) return;

      final message = switch (error.code) {
        'IR_EMITTER_UNAVAILABLE' =>
          'No usable IR emitter is available.',
        'UNSUPPORTED_IR_FREQUENCY' =>
          'The device does not support a sufficiently close carrier frequency.',
        'IR_TRANSMISSION_NOT_CONFIRMED' =>
          'Android did not confirm the transmission.',
        _ => error.message ?? error.code,
      };

      _showMessage('Transmission failed: $message');
    } on UnsupportedError catch (error) {
      if (!mounted) return;
      _showMessage('Unsupported protocol: $error');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Transmission failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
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

class _TVControlScreenState
    extends State<TVControlScreen>
    with _IrRemoteActionHandler<TVControlScreen> {

  @override
  RemoteCommandMapper get actionMapper => widget.mapper;

  @override
  IrCommandSender get actionSender => widget.sender;

    late String deviceBrandCombo;

    @override
    void initState() {
      super.initState();
      deviceBrandCombo = '${widget.profile.category} - ${widget.profile.brand}';
    }

    @override
    Widget build(BuildContext context) {

      const double circularButtonSize = 64.0;
      const double capsuleButtonWidth = 80.0;
      const double capsuleButtonHeight = 160.0;
      final double placeholderButtonWidth = (MediaQuery.of(context).size.width - 60) / 3;
      const double placeholderButtonHeight = 50.0;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false, //  back button
        backgroundColor: const Color(0xFF222222), // Set AppBar color
        iconTheme: const IconThemeData(color: Colors.white), // Set back button color
        title: Text(
          'Control $deviceBrandCombo', // Display deviceName and brand in title
          style: const TextStyle(color: Colors.white), // Set AppBar text color
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              MyDevicesManager().isFavorite(deviceBrandCombo) ? Icons.favorite : Icons.favorite_border,
              color: MyDevicesManager().isFavorite(deviceBrandCombo) ? Colors.red : Colors.white,
            ),
            onPressed: () {
              setState(() {
                MyDevicesManager().toggleFavorite(deviceBrandCombo);
            });
            }
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF222222),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildPowerControls(
                      context,
                      widget.mapper,
                      circularButtonSize,
                      Colors.red,
                      _handleAction,
                    ),
                    _buildActionButton(
                      mapper: widget.mapper,
                      action: RemoteAction.mute,
                      button: _buildCircularButton(
                        context,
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
                    context: context,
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
                  const SizedBox(width: 20.0),
                  _buildConcentricCircleButton(
                    context,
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
                  _buildCapabilityCapsule(
                    context: context,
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
                        action: RemoteAction.exit,
                        button: _buildCircularButton(
                          context,
                          circularButtonSize,
                          'Back',
                          Icons.keyboard_backspace_rounded,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.exit),
                        ),
                      ),
                    _buildActionButton(
                      mapper: widget.mapper,
                      action: RemoteAction.source,
                      button: _buildCircularButton(
                        context,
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
                        context,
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
                          context,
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
              const SizedBox(height: 20.0),
              Wrap(
                spacing: 10.0,
                runSpacing: 10.0,
                alignment: WrapAlignment.center,
                children: List.generate(3, (index) {
                  return _buildRoundedRectangularButton(context, placeholderButtonWidth, placeholderButtonHeight, 'Button ${index + 1}', Icons.add_circle_outlined, Colors.white);
                }),
              ),
              const SizedBox(height: 20.0),
              ElevatedButton(
                onPressed: () {
                  _showKeypad(context);
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(8.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  backgroundColor: const Color(0xFF454545),
                  foregroundColor: Colors.white,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.dialpad, color: Colors.white),
                    SizedBox(width: 8.0),
                    Text('Keypad', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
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

  late String deviceBrandCombo;

  @override
  void initState() {
    super.initState();
    deviceBrandCombo =
        '${widget.profile.category} - ${widget.profile.brand}';
  }

  @override
  Widget build(BuildContext context) {
    final double buttonWidth =
        (MediaQuery.of(context).size.width - 60) / 3;
    const double buttonHeight = 50.0;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFF222222),
        title: Text(
          'Control $deviceBrandCombo',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              MyDevicesManager().isFavorite(deviceBrandCombo)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: MyDevicesManager().isFavorite(deviceBrandCombo)
                  ? Colors.red
                  : Colors.white,
            ),
            onPressed: () {
              setState(() {
                MyDevicesManager().toggleFavorite(deviceBrandCombo);
              });
            },
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF222222),
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const SizedBox(height: 20.0),

            // Power
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildPowerControls(
                  context,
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
                        context,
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
                        context,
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
                  context: context,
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
                        context,
                        buttonWidth / 2,
                        'Fan',
                        Icons.air,
                        Colors.white,
                        onPressed: () => _handleAction(RemoteAction.fanSpeed),
                      ),
                    ),
                    const SizedBox(height: 8.0),
                    _buildActionButton(
                      mapper: widget.mapper,
                      action: RemoteAction.select,
                      button: _buildCircularButton(
                        context,
                        buttonWidth / 2,
                        'OK',
                        Icons.check,
                        Colors.white,
                        onPressed: () => _handleAction(RemoteAction.select),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 20.0),

            // Timer controls
            _buildTimerControls(
              context,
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
                    context,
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
          ],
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
  State<ProjectorControlScreen> createState() =>
      _ProjectorControlScreenState();
}

class _ProjectorControlScreenState
    extends State<ProjectorControlScreen>
    with _IrRemoteActionHandler<ProjectorControlScreen> {
  @override
  RemoteCommandMapper get actionMapper => widget.mapper;

  @override
  IrCommandSender get actionSender => widget.sender;

  late String deviceBrandCombo;

  @override
  void initState() {
    super.initState();
    deviceBrandCombo =
        '${widget.profile.category} - ${widget.profile.brand}';
  }

  @override
  Widget build(BuildContext context) {
    const double circularButtonSize = 64.0;
    const double capsuleButtonWidth = 80.0;
    const double capsuleButtonHeight = 160.0;

    final double buttonWidth =
        (MediaQuery.of(context).size.width - 60) / 3;

    const double buttonHeight = 50.0;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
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
              MyDevicesManager().isFavorite(deviceBrandCombo)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: MyDevicesManager().isFavorite(deviceBrandCombo)
                  ? Colors.red
                  : Colors.white,
            ),
            onPressed: () {
              setState(() {
                MyDevicesManager().toggleFavorite(deviceBrandCombo);
              });
            },
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF222222),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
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
                        context,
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
                          context,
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
                    context: context,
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
                        action: RemoteAction.exit,
                        button: _buildCircularButton(
                          context,
                          circularButtonSize,
                          'Back',
                          Icons.keyboard_backspace_rounded,
                          Colors.white,
                          onPressed: () => _handleAction(RemoteAction.exit),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildActionButton(
                        mapper: widget.mapper,
                        action: RemoteAction.home,
                        button: _buildCircularButton(
                          context,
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

              const SizedBox(height: 20.0),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [],
                ),
              ),

              const SizedBox(height: 20.0),

              // Directional pad
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildConcentricCircleButton(
                    context,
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
                        context,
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
                        context,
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

              // Media controls
              Wrap(
                spacing: 10.0,
                runSpacing: 10.0,
                alignment: WrapAlignment.center,
                children: [
                  _buildActionButton(
                    mapper: widget.mapper,
                    action: RemoteAction.rewind,
                    button: _buildRoundedRectangularButton(
                      context,
                      buttonWidth,
                      buttonHeight,
                      'Rewind',
                      Icons.fast_rewind_sharp,
                      Colors.white,
                      onPressed: () => _handleAction(RemoteAction.rewind),
                    ),
                  ),
                  _buildActionButton(
                    mapper: widget.mapper,
                    action: RemoteAction.playPause,
                    button: _buildRoundedRectangularButton(
                      context,
                      buttonWidth,
                      buttonHeight,
                      'Play/Pause',
                      Icons.play_arrow,
                      Colors.white,
                      onPressed: () => _handleAction(RemoteAction.playPause),
                    ),
                  ),
                  _buildActionButton(
                    mapper: widget.mapper,
                    action: RemoteAction.forward,
                    button: _buildRoundedRectangularButton(
                      context,
                      buttonWidth,
                      buttonHeight,
                      'Forward',
                      Icons.fast_forward_sharp,
                      Colors.white,
                      onPressed: () => _handleAction(RemoteAction.forward),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _buildTimerControls(
  BuildContext context,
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
      context,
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
  BuildContext context,
  RemoteCommandMapper mapper,
  double buttonSize,
  Color color,
  ValueChanged<RemoteAction> onAction,
) {
  if (mapper.supports(RemoteAction.power)) {
    return _buildCircularButton(
      context,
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
          context,
          buttonSize,
          'Power On',
          Icons.power_settings_new,
          color,
          onPressed: () => onAction(RemoteAction.powerOn),
        ),
      if (hasPowerOn && hasPowerOff)
        const SizedBox(height: 8),
      if (hasPowerOff)
        _buildCircularButton(
          context,
          buttonSize,
          'Power Off',
          Icons.power_settings_new,
          color,
          onPressed: () => onAction(RemoteAction.powerOff),
        ),
    ],
  );
}

void _showKeypad(BuildContext context) {
showModalBottomSheet(
  context: context,
  builder: (context) {
    return Container(
      color: const Color(0xFF222222),
      padding: const EdgeInsets.all(16.0),
      height: MediaQuery.of(context).size.height * 0.5,
      child: Column(
        children: [
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: [
              for (int i = 1; i <= 9; i++)
                _buildKeypadButton(context, i, getLabel(i)),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 64) / 3,
              ),
              _buildKeypadButton(context, 0, getLabel(0)),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 64) / 3,
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

Widget _buildKeypadButton(BuildContext context, int number, String label) {
  return SizedBox(
    width: (MediaQuery.of(context).size.width - 64) / 3,
    child: Column(
      children: [
        ElevatedButton(
          onPressed: () {
            // Add functionality for number buttons
          },
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(16.0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.0),
            ),
            backgroundColor: const Color(0xFF454545),
            foregroundColor: Colors.white,
          ),
          child: Text('$number', style: const TextStyle(fontSize: 24.0)),
        ),
        Text(label, style: const TextStyle(color: Colors.orange)),
      ],
    ),
  );
}

String getLabel(int number) {
  const labels = ['@', 'ABC', 'DEF', 'GHI', 'JKL', 'MNO', 'PQRS', 'TUV', 'WXYZ', '.,#'];
  if (number >= 1 && number <= 9) {
    return labels[number - 1];
  } else if (number == 0) {
    return labels[9];
  } else {
    return '';
  }
}

Widget _buildCircularButton(
  BuildContext context,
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
  required BuildContext context,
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
      context,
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

  return _buildCircularButton(
    context,
    width,
    label,
    icon,
    color,
    onPressed: () => onAction(action),
  );
}

Widget _buildCapsuleButton(
  BuildContext context,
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
  BuildContext context,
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
              context,
              Icons.arrow_drop_up,
              color,
              onUp,
            ),
          ),
          Positioned(
            bottom: 0,
            child: _buildArrowButton(
              context,
              Icons.arrow_drop_down,
              color,
              onDown,
            ),
          ),
          Positioned(
            left: 0,
            child: _buildArrowButton(
              context,
              Icons.arrow_left,
              color,
              onLeft,
            ),
          ),
          Positioned(
            right: 0,
            child: _buildArrowButton(
              context,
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
  BuildContext context,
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
  BuildContext context,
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