
class IrCommand {
  final String functionName;
  final String protocol;
  final String device;
  final String subdevice;
  final String function;

  const IrCommand({
    required this.functionName,
    required this.protocol,
    required this.device,
    required this.subdevice,
    required this.function,
  });

  factory IrCommand.fromCsvRow(List<dynamic> row) {
    if (row.length < 5) {
      throw FormatException(
        'Invalid IR command row: expected 5 columns, got ${row.length}.',
      );
    }

    return IrCommand(
      functionName: row[0].toString().trim(),
      protocol: row[1].toString().trim(),
      device: row[2].toString().trim(),
      subdevice: row[3].toString().trim(),
      function: row[4].toString().trim(),
    );
  }

  @override
  String toString() => '$functionName ($protocol)';
}
