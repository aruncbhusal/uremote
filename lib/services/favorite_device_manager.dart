import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/device_profile.dart';

class FavoriteDeviceManager {
  FavoriteDeviceManager._(this._preferences);

  static const String _storageKey = 'favorite_device_profiles';

  final SharedPreferences _preferences;
  final Map<String, DeviceProfile> _favorites = {};

  static Future<FavoriteDeviceManager> create({
    SharedPreferences? preferences,
  }) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final manager = FavoriteDeviceManager._(prefs);

    manager._loadFavorites();

    return manager;
  }

  List<DeviceProfile> get favorites => List.unmodifiable(_favorites.values);

  bool isFavorite(DeviceProfile profile) {
    return _favorites.containsKey(profile.assetPath);
  }

  void _loadFavorites() {
    final storedProfiles = _preferences.getStringList(_storageKey) ?? [];

    for (final entry in storedProfiles) {
      try {
        final decoded = jsonDecode(entry);

        if (decoded is! Map<String, dynamic>) continue;

        final category = decoded['category'];
        final brand = decoded['brand'];
        final filename = decoded['filename'];
        final assetPath = decoded['assetPath'];

        if (category is! String ||
            brand is! String ||
            filename is! String ||
            assetPath is! String) {
          continue;
        }

        final profile = DeviceProfile(
          category: category,
          brand: brand,
          filename: filename,
        );

        // Reject records whose stored path does not match the profile fields.
        if (profile.assetPath != assetPath) continue;

        _favorites[profile.assetPath] = profile;
      } catch (_) {
        // Skip malformed records and continue loading the remaining favorites.
      }
    }
  }

  Future<void> toggleFavorite(DeviceProfile profile) async {
    final path = profile.assetPath;
    final previous = _favorites[path];

    if (previous == null) {
      _favorites[path] = profile;
    } else {
      _favorites.remove(path);
    }

    final serialized = _favorites.values.map((favorite) {
      return jsonEncode({
        'assetPath': favorite.assetPath,
        'category': favorite.category,
        'brand': favorite.brand,
        'filename': favorite.filename,
      });
    }).toList();

    final saved = await _preferences.setStringList(
      _storageKey,
      serialized,
    );

    if (!saved) {
      if (previous == null) {
        _favorites.remove(path);
      } else {
        _favorites[path] = previous;
      }

      throw StateError('Could not persist favorite devices.');
    }
  }
}
