
class DeviceProfile {
  final String category;
  final String brand;
  final String filename;

  const DeviceProfile({
    required this.category,
    required this.brand,
    required this.filename,
  });

  String get assetPath => 'assets/irdb/$category/$filename';

  String get displayName {
    return filename
        .replaceAll('.csv', '')
        .replaceAll('_', ' ');
  }

  @override
  String toString() => '$brand - $displayName';
}
