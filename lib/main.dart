import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/home_screen.dart';
import 'services/favorite_device_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  favoriteDevices = await FavoriteDeviceManager.create();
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
