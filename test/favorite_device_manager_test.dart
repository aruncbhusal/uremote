import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uremote/models/device_profile.dart';
import 'package:uremote/services/favorite_device_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FavoriteDeviceManager', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('starts with no favorites', () async {
      final manager = await FavoriteDeviceManager.create();

      expect(manager.favorites, isEmpty);
    });

    test('adds and persists a favorite profile', () async {
      final manager = await FavoriteDeviceManager.create();

      const profile = DeviceProfile(
        category: 'Projector',
        brand: 'InFocus',
        filename: 'InFocus_Modern.csv',
      );

      await manager.toggleFavorite(profile);

      expect(manager.isFavorite(profile), isTrue);
      expect(manager.favorites, [profile]);

      final restored = await FavoriteDeviceManager.create();

      expect(restored.isFavorite(profile), isTrue);
      expect(restored.favorites.single.assetPath, profile.assetPath);
    });

    test('removes and persists a favorite', () async {
      final manager = await FavoriteDeviceManager.create();

      const profile = DeviceProfile(
        category: 'TV',
        brand: 'Samsung',
        filename: 'Samsung_Universal.csv',
      );

      await manager.toggleFavorite(profile);
      await manager.toggleFavorite(profile);

      expect(manager.isFavorite(profile), isFalse);
      expect(manager.favorites, isEmpty);

      final restored = await FavoriteDeviceManager.create();

      expect(restored.favorites, isEmpty);
    });

    test('distinguishes profiles belonging to the same brand', () async {
      final manager = await FavoriteDeviceManager.create();

      const modern = DeviceProfile(
        category: 'Projector',
        brand: 'InFocus',
        filename: 'InFocus_Modern.csv',
      );

      const legacy = DeviceProfile(
        category: 'Projector',
        brand: 'InFocus',
        filename: 'InFocus_Legacy.csv',
      );

      await manager.toggleFavorite(modern);
      await manager.toggleFavorite(legacy);

      expect(manager.favorites, hasLength(2));
      expect(manager.isFavorite(modern), isTrue);
      expect(manager.isFavorite(legacy), isTrue);

      await manager.toggleFavorite(modern);

      expect(manager.favorites, [legacy]);
    });

    test('ignores malformed persisted entries', () async {
      SharedPreferences.setMockInitialValues({
        'favorite_device_profiles': [
          'not valid JSON',
          '{"category":"TV","brand":"Samsung"}',
          '{"category":"TV","brand":"Samsung",'
              '"filename":"Samsung_Universal.csv",'
              '"assetPath":"assets/irdb/Projector/wrong.csv"}',
        ],
      });

      final manager = await FavoriteDeviceManager.create();

      expect(manager.favorites, isEmpty);
    });
  });
}
