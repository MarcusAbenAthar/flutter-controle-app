import 'money.dart';

/// Strict parser for Brazilian currency input.
///
/// Examples:
/// - "R$ 1.234,56" -> 123456 cents
/// - "R$ 1.234" -> 123400 cents (grouped thousands, not R$ 1,23)
/// - "12,5" -> 1250 cents
/// - malformed grouping or more than two decimal digits -> null
class BrazilianMoneyParser {
  const BrazilianMoneyParser();

  Money? parse(String input) {
    var value = input
        .trim()
        .replaceAll(RegExp(r'r\, '')
        .replaceAll(RegExp(r'\s+'), '');
    if (value.isEmpty) return null;

    var negative = false;
    if (value.startsWith('-') || value.startsWith('+')) {
      negative = value.startsWith('-');
      value = value.substring(1);
    }
    if (value.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(value)) {
      return null;
    }

    final commaCount = ','.allMatches(value).length;
    if (commaCount > 1) return null;

    String integerPart;
    String fractionPart;
    if (commaCount == 1) {
      final parts = value.split(',');
      integerPart = parts[0];
      fractionPart = parts[1];
      if (fractionPart.isEmpty || fractionPart.length > 2 ||
          !RegExp(r'^\d+$').hasMatch(fractionPart)) {
        return null;
      }
      if (!_validGroupedInteger(integerPart)) return null;
    } else {
      fractionPart = '';
      if (value.contains('.')) {
        final groups = value.split('.');
        final looksLikeThousands = groups.length > 1 &&
            groups.first.isNotEmpty &&
            groups.first.length <= 3 &&
            RegExp(r'^\d{1,3}$').hasMatch(groups.first) &&
            groups.skip(1).every((g) => RegExp(r'^\d{3}$').hasMatch(g));
        if (looksLikeThousands) {
          integerPart = groups.join();
        } else if (groups.length == 2 &&
            groups.first.isNotEmpty &&
            RegExp(r'^\d+$').hasMatch(groups.first) &&
            RegExp(r'^\d{1,2}$').hasMatch(groups.last)) {
          integerPart = groups.first;
          fractionPart = groups.last;
        } else {
          return null;
        }
      } else {
        integerPart = value;
        if (!RegExp(r'^\d+$').hasMatch(integerPart)) return null;
      }
    }

    if (integerPart.isEmpty) return null;
    final whole = int.tryParse(integerPart);
    final fraction = fractionPart.isEmpty
        ? 0
        : int.parse(fractionPart.padRight(2, '0'));
    if (whole == null) return null;
    final cents = whole * 100 + fraction;
    return Money(negative ? -cents : cents);
  }

  bool _validGroupedInteger(String value) {
    if (value.isEmpty) return false;
    if (!value.contains('.')) return RegExp(r'^\d+$').hasMatch(value);
    final groups = value.split('.');
    return RegExp(r'^\d{1,3}$').hasMatch(groups.first) &&
        groups.skip(1).every((group) => RegExp(r'^\d{3}$').hasMatch(group));
  }
}
, caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), '');
    if (value.isEmpty) return null;

    var negative = false;
    if (value.startsWith('-') || value.startsWith('+')) {
      negative = value.startsWith('-');
      value = value.substring(1);
    }
    if (value.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(value)) {
      return null;
    }

    final commaCount = ','.allMatches(value).length;
    if (commaCount > 1) return null;

    String integerPart;
    String fractionPart;
    if (commaCount == 1) {
      final parts = value.split(',');
      integerPart = parts[0];
      fractionPart = parts[1];
      if (fractionPart.isEmpty || fractionPart.length > 2 ||
          !RegExp(r'^\d+$').hasMatch(fractionPart)) {
        return null;
      }
      if (!_validGroupedInteger(integerPart)) return null;
    } else {
      fractionPart = '';
      if (value.contains('.')) {
        final groups = value.split('.');
        final looksLikeThousands = groups.length > 1 &&
            groups.first.isNotEmpty &&
            groups.first.length <= 3 &&
            RegExp(r'^\d{1,3}$').hasMatch(groups.first) &&
            groups.skip(1).every((g) => RegExp(r'^\d{3}$').hasMatch(g));
        if (looksLikeThousands) {
          integerPart = groups.join();
        } else if (groups.length == 2 &&
            groups.first.isNotEmpty &&
            RegExp(r'^\d+$').hasMatch(groups.first) &&
            RegExp(r'^\d{1,2}$').hasMatch(groups.last)) {
          integerPart = groups.first;
          fractionPart = groups.last;
        } else {
          return null;
        }
      } else {
        integerPart = value;
        if (!RegExp(r'^\d+$').hasMatch(integerPart)) return null;
      }
    }

    if (integerPart.isEmpty) return null;
    final whole = int.tryParse(integerPart);
    final fraction = fractionPart.isEmpty
        ? 0
        : int.parse(fractionPart.padRight(2, '0'));
    if (whole == null) return null;
    final cents = whole * 100 + fraction;
    return Money(negative ? -cents : cents);
  }

  bool _validGroupedInteger(String value) {
    if (value.isEmpty) return false;
    if (!value.contains('.')) return RegExp(r'^\d+$').hasMatch(value);
    final groups = value.split('.');
    return RegExp(r'^\d{1,3}$').hasMatch(groups.first) &&
        groups.skip(1).every((group) => RegExp(r'^\d{3}$').hasMatch(group));
  }
}
