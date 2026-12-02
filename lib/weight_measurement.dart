import 'dart:typed_data';

class WeightMeasurement {
  final double weight;
  final String unit;
  final bool hasTimestamp;
  final bool hasUserId;
  final bool hasBmiAndHeight;

  WeightMeasurement({
    required this.weight,
    required this.unit,
    required this.hasTimestamp,
    required this.hasUserId,
    required this.hasBmiAndHeight,
  });

  static WeightMeasurement? tryParse(List<int> bytes) {
    if (bytes.length < 3) return null;
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final flags = data.getUint8(0);
    final isImperial = flags & 0x01 != 0;
    final hasTimestamp = flags & 0x02 != 0;
    final hasUserId = flags & 0x04 != 0;
    final hasBmiAndHeight = flags & 0x08 != 0;

    final rawWeight = data.getUint16(1, Endian.little);
    final weight = isImperial ? rawWeight * 0.01 : rawWeight * 0.005;
    final unit = isImperial ? 'lb' : 'kg';

    return WeightMeasurement(
      weight: weight,
      unit: unit,
      hasTimestamp: hasTimestamp,
      hasUserId: hasUserId,
      hasBmiAndHeight: hasBmiAndHeight,
    );
  }
}
