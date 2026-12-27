import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/services.dart';

import '../models/device_profile.dart';
import '../models/ir_command.dart';

class DeviceRepository {
  DeviceRepository._();

  static final DeviceRepository instance = DeviceRepository._();

  static const String _indexPath = 'assets/irdb/index.json';

  static const List<String> _requiredColumns = [
    'functionname',
    'protocol',
    'device',
    'subdevice',
    'function',
  ];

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

    return profileData.map((filename) {
      if (filename is! String || filename.trim().isEmpty) {
        throw FormatException('Invalid profile filename for $brand.');
      }

      return DeviceProfile(
        category: category,
        brand: brand,
        filename: filename.trim(),
      );
    }).toList();
  }

  Future<List<IrCommand>> getCommands(DeviceProfile profile) async {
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
    return parseCommands(csvString, source: assetPath);
  }

  /// Parses an IRDB CSV using its column names rather than fixed positions.
  ///
  /// Required columns may appear in any order. Additional columns are
  /// permitted, but required values must be present and valid.
  ///
  /// Numeric validation is intentionally limited to integer syntax here.
  /// Protocol-specific ranges are validated by the encoder.
  static List<IrCommand> parseCommands(
    String csvString, {
    String source = 'CSV',
  }) {
    final rows = Csv().decode(csvString);

    final headerRowIndex = rows.indexWhere(
      (row) => row.any((value) => value.toString().trim().isNotEmpty),
    );

    if (headerRowIndex == -1) {
      throw FormatException('Empty IRDB profile: $source');
    }

    final header = rows[headerRowIndex]
        .map((value) => _normalizeHeader(value.toString()))
        .toList();

    final columnIndices = <String, int>{};

    for (var i = 0; i < header.length; i++) {
      final column = header[i];

      if (column.isEmpty) continue;

      if (_requiredColumns.contains(column) &&
          columnIndices.containsKey(column)) {
        throw FormatException(
          'Duplicate required column "$column" in $source.',
        );
      }

      columnIndices.putIfAbsent(column, () => i);
    }

    final missingColumns = _requiredColumns
        .where((column) => !columnIndices.containsKey(column))
        .toList();

    if (missingColumns.isNotEmpty) {
      throw FormatException(
        'Missing required column(s) in $source: '
        '${missingColumns.join(', ')}.',
      );
    }

    final commands = <IrCommand>[];

    for (var rowIndex = headerRowIndex + 1;
        rowIndex < rows.length;
        rowIndex++) {
      final row = rows[rowIndex];

      if (row.every((value) => value.toString().trim().isEmpty)) {
        continue;
      }

      final values = <String>[];

      for (final column in _requiredColumns) {
        final columnIndex = columnIndices[column]!;

        if (columnIndex >= row.length) {
          throw FormatException(
            'Missing value for "$column" in $source, '
            'row ${rowIndex + 1}.',
          );
        }

        final value = row[columnIndex].toString().trim();

        if (value.isEmpty) {
          throw FormatException(
            'Empty value for "$column" in $source, '
            'row ${rowIndex + 1}.',
          );
        }

        values.add(value);
      }

      for (final numericColumn in ['device', 'subdevice', 'function']) {
        final value = values[_requiredColumns.indexOf(numericColumn)];

        if (int.tryParse(value) == null) {
          throw FormatException(
            'Invalid integer in "$numericColumn" in $source, '
            'row ${rowIndex + 1}: "$value".',
          );
        }
      }

      commands.add(IrCommand.fromCsvRow(values));
    }

    if (commands.isEmpty) {
      throw FormatException('No commands found in $source.');
    }

    return commands;
  }

  static String _normalizeHeader(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }
}
