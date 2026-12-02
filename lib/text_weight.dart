import 'dart:convert';

class TextWeightReading {
  final double value;
  final String rawNumber;
  final String? unit;

  TextWeightReading(this.value, this.rawNumber, this.unit);

  static TextWeightReading? tryParse(String text) {
    final numberMatch = RegExp(r'[-+]?\d+(\.\d+)?').firstMatch(text);
    if (numberMatch == null) return null;
    final rawNumber = numberMatch.group(0)!;
    final value = double.tryParse(rawNumber);
    if (value == null) return null;

    final lower = text.toLowerCase();
    String? unit;
    for (final candidate in ['kg', 'lbs', 'lb', 'oz', 'g']) {
      if (lower.contains(candidate)) {
        unit = candidate;
        break;
      }
    }

    return TextWeightReading(value, rawNumber, unit);
  }
}

String? tryDecodeText(List<int> bytes) {
  if (bytes.isEmpty) return null;
  try {
    final text = utf8.decode(bytes, allowMalformed: false);
    if (text.isEmpty) return null;
    final printable = text.runes.where((r) => (r >= 32 && r < 127) || r == 10 || r == 13).length;
    if (printable / text.length < 0.8) return null;
    return text.trim();
  } catch (_) {
    return null;
  }
}
