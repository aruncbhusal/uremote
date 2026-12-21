
import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/services.dart';

import '../models/device_profile.dart';
import '../models/ir_command.dart';

class DeviceRepository {
  DeviceRepository._();

  static final DeviceRepository instance = DeviceRepository._();

  static const String _indexPath = 'assets/irdb/index.json';

  Map<String, dynamic>? _index;

  final Map<String, Future<List<IrCommand>>> _commandCache = {};

  Future<Map<String, dynamic>> _loadIndex() async {
    if (_index != null) return _index!;

    final jsonString = await rootBundle.loadString(_indexPath);
    final decoded = jsonDecode(jsonString);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('IRDB index must be a JSON object.');
    }

    _index = decoded;
    return _index!;
  }

  Future<List<String>> getCategories() async {
    final index = await _loadIndex();

    return index.keys.toList()..sort();
  }

  Future<List<String>> getBrands(String category) async {
    final index = await _loadIndex();
    final categoryData = index[category];

    if (categoryData == null) {
      throw FormatException('Unknown device category: $category');
    }

    if (categoryData is! Map<String, dynamic>) {
      throw FormatException('Invalid category data for $category.');
    }

    return categoryData.keys.toList()..sort();
  }

  Future<List<DeviceProfile>> getProfiles(
    String category,
    String brand,
  ) async {
    final index = await _loadIndex();
    final categoryData = index[category];

    if (categoryData is! Map<String, dynamic>) {
      throw FormatException('Unknown device category: $category');
    }

    final profileData = categoryData[brand];

    if (profileData is! List) {
      throw FormatException('No profiles found for $brand.');
    }

    final profiles = profileData.map((filename) {
      if (filename is! String || filename.trim().isEmpty) {
        throw FormatException(
          'Invalid profile filename for $brand.',
        );
      }

      return DeviceProfile(
        category: category,
        brand: brand,
        filename: filename.trim(),
      );
    }).toList();

    return profiles;
  }

  Future<List<IrCommand>> getCommands(
    DeviceProfile profile,
  ) async {
    final assetPath = profile.assetPath;

    if (_commandCache.containsKey(assetPath)) {
      return _commandCache[assetPath]!;
    }

    final future = _loadCommands(assetPath);
    _commandCache[assetPath] = future;

    try {
      return await future;
    } catch (_) {
      _commandCache.remove(assetPath);
      rethrow;
    }
  }

  Future<List<IrCommand>> _loadCommands(String assetPath) async {
    final csvString = await rootBundle.loadString(assetPath);

    final rows = Csv().decode(csvString);

    if (rows.isEmpty) {
      throw FormatException('Empty IRDB profile: $assetPath');
    }

    final header = rows.first
        .map((value) => value.toString().trim().toLowerCase())
        .toList();

    const expectedHeader = [
      'functionname',
      'protocol',
      'device',
      'subdevice',
      'function',
    ];

    if (header.length < expectedHeader.length ||
        !expectedHeader.every(
          (column) => header.contains(column),
        )) {
      throw FormatException(
        'Unexpected CSV header in $assetPath.',
      );
    }

    final commands = <IrCommand>[];

    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];

      if (row.every((value) => value.toString().trim().isEmpty)) {
        continue;
      }

      commands.add(IrCommand.fromCsvRow(row));
    }

    if (commands.isEmpty) {
      throw FormatException(
        'No commands found in $assetPath.',
      );
    }

    return commands;
  }
}
