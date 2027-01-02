/// Monetary value represented only as integer cents.
extension type const Money(int cents) {
  static const zero = Money(0);

  Money operator +(Money other) => Money(cents + other.cents);
  Money operator -(Money other) => Money(cents - other.cents);
  Money operator -() => Money(-cents);

  bool get isNegative => cents < 0;
  bool get isPositive => cents > 0;
  bool get isZero => cents == 0;

  /// Converts a decimal amount to cents with half-away-from-zero rounding.
  /// Parsing the decimal representation avoids binary floating-point ties.
  factory Money.fromDecimal(num value) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Must be finite');
    }

    final match = RegExp(
      r'^([+-]?)(\d+)(?:\.(\d+))?(?:e([+-]?\d+))?$',
      caseSensitive: false,
    ).firstMatch(value.toString());
    if (match == null) {
      throw ArgumentError.value(value, 'value', 'Invalid decimal');
    }

    final negative = match.group(1) == '-';
    final whole = match.group(2)!;
    final fraction = match.group(3) ?? '';
    final exponent = int.tryParse(match.group(4) ?? '0') ?? 0;
    final digits = BigInt.parse('$whole$fraction');
    final shift = 2 - fraction.length + exponent;

    late final BigInt magnitude;
    if (shift >= 0) {
      magnitude = digits * BigInt.from(10).pow(shift);
    } else {
      final divisor = BigInt.from(10).pow(-shift);
      final quotient = digits ~/ divisor;
      final remainder = digits.remainder(divisor);
      magnitude =
          quotient +
          (remainder * BigInt.two >= divisor ? BigInt.one : BigInt.zero);
    }

    final signed = negative ? -magnitude : magnitude;
    return Money(signed.toInt());
  }

  String toStorage() => cents.toString();

  factory Money.fromStorage(String value) {
    final parsed = int.tryParse(value);
    if (parsed == null) {
      throw FormatException('Invalid money storage value', value);
    }
    return Money(parsed);
  }
}
