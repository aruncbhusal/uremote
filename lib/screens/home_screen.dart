import 'package:flutter/material.dart';

import 'device_selection_screens.dart';
import 'ir_diagnostics_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final double buttonSize = (MediaQuery.of(context).size.width / 2 - 24)
        .clamp(120.0, 180.0)
        .toDouble();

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MyDevicesScreen(),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16.0),
                            backgroundColor: const Color(0xFF454545),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 50),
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
                            _buildSquareButton(
                              context,
                              buttonSize,
                              'TV',
                              Icons.tv,
                              Colors.white,
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const BrandScreen(deviceName: 'TV'),
                                  ),
                                );
                              },
                            ),
                            _buildSquareButton(
                              context,
                              buttonSize,
                              'Air Conditioner',
                              Icons.ac_unit,
                              Colors.white,
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const BrandScreen(
                                      deviceName: 'Air Conditioner',
                                    ),
                                  ),
                                );
                              },
                            ),
                            _buildSquareButton(
                              context,
                              buttonSize,
                              'Projector',
                              Icons.videocam,
                              Colors.white,
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const BrandScreen(
                                        deviceName: 'Projector'),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10.0),
                      _buildSquareButton(
                        context,
                        buttonSize - 24,
                        'Add your own device',
                        Icons.add,
                        Colors.white,
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Custom device profiles are not supported yet. '
                                'Contributions are welcome on GitHub.',
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSquareButton(
    BuildContext context,
    double size,
    String label,
    IconData icon,
    Color color, {
    VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: size,
      height: size,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.all(8.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
          backgroundColor: const Color(0xFF454545),
          foregroundColor: color,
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
