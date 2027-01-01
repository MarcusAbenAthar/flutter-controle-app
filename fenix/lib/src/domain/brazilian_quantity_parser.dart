/// Parses non-negative Brazilian decimal quantities into scaled integers.
///
/// The caller chooses the scale: kilometres use 3 (metres), minutes use 0.
/// A dot-only value with valid three-digit groups is interpreted as thousands;
/// comma is the decimal separator.
class BrazilianQuantityParser {
  const BrazilianQuantityParser();

  int? parseScaled(String input, {required int scale}) {
    if (scale < 0 || scale > 6) {
      throw ArgumentError.value(scale, 'scale');
    }
    var value = input.trim().replaceAll(RegExp(r'\s+'), '');
    if (value.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(value)) {
      return null;
    }

    final commas = ','.allMatches(value).length;
    if (commas > 1) return null;

    late String integerPart;
    var fractionPart = '';

    if (commas == 1) {
      final parts = value.split(',');
      integerPart = parts.first;
      fractionPart = parts.last;
      if (fractionPart.isEmpty ||
          fractionPart.length > scale ||
          !RegExp(r'^\d+$').hasMatch(fractionPart) ||
          !_validGroupedInteger(integerPart)) {
        return null;
      }
    } else if (value.contains('.')) {
      final groups = value.split('.');
      final thousands =
          groups.length > 1 &&
          RegExp(r'^\d{1,3}$').hasMatch(groups.first) &&
          groups.skip(1).every((group) => RegExp(r'^\d{3}$').hasMatch(group));
      if (thousands) {
        integerPart = groups.join();
      } else if (scale > 0 &&
          groups.length == 2 &&
          RegExp(r'^\d+$').hasMatch(groups.first) &&
          groups.last.isNotEmpty &&
          groups.last.length <= scale &&
          RegExp(r'^\d+$').hasMatch(groups.last)) {
        integerPart = groups.first;
        fractionPart = groups.last;
      } else {
        return null;
      }
    } else {
      integerPart = value;
      if (!RegExp(r'^\d+$').hasMatch(integerPart)) return null;
    }

    if (integerPart.isEmpty) return null;
    final whole = BigInt.tryParse(integerPart.replaceAll('.', ''));
    if (whole == null) return null;
    final fraction = fractionPart.isEmpty
        ? BigInt.zero
        : BigInt.parse(fractionPart.padRight(scale, '0'));
    final factor = BigInt.from(10).pow(scale);
    return (whole * factor + fraction).toInt();
  }

  bool _validGroupedInteger(String value) {
    if (value.isEmpty) return false;
    if (!value.contains('.')) return RegExp(r'^\d+$').hasMatch(value);
    final groups = value.split('.');
    return RegExp(r'^\d{1,3}$').hasMatch(groups.first) &&
        groups.skip(1).every((group) => RegExp(r'^\d{3}$').hasMatch(group));
  }
}
