import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/device_profile.dart';
import '../repositories/device_repository.dart';
import 'remote_control_screens.dart';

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
            return const Center(
              child: Text(
                'Could not load brands. Please try again.',
                style: TextStyle(color: Colors.white),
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
                        const SnackBar(
                          content: Text(
                              'Could not load profiles. Please try again.'),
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

class MyDevicesScreen extends StatefulWidget {
  const MyDevicesScreen({super.key});

  @override
  State<MyDevicesScreen> createState() => _MyDevicesScreenState();
}

class _MyDevicesScreenState extends State<MyDevicesScreen> {
  @override
  Widget build(BuildContext context) {
    final devices = favoriteDevices.favorites;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Devices'),
        backgroundColor: const Color(0xFF222222),
      ),
      backgroundColor: const Color(0xFF222222),
      body: devices.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No favorite devices yet.\n'
                  'Open a remote and tap the heart icon to save it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            )
          : ListView.builder(
              itemCount: devices.length,
              itemBuilder: (context, index) {
                final profile = devices[index];

                return ListTile(
                  title: Text(
                    '${profile.brand} - ${profile.displayName}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    profile.category,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  onTap: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DeviceControl(profile: profile),
                      ),
                    );

                    if (!mounted) return;
                    setState(() {});
                  },
                );
              },
            ),
    );
  }
}
