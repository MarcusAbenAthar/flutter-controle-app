/// Monetary value represented only as integer cents.
extension type const Money(int cents) {
  static const zero = Money(0);

  Money operator +(Money other) => Money(cents + other.cents);
  Money operator -(Money other) => Money(cents - other.cents);
  Money operator -() => Money(-cents);

  bool get isNegative => cents < 0;
  bool get isPositive => cents > 0;
  bool get isZero => cents == 0;

  /// Converts a decimal amount to cents using exact decimal text and
  /// half-away-from-zero rounding. Avoids binary floating-point tie errors.
  factory Money.fromDecimal(num value) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Must be finite');
    }

    final raw = value.toString().toLowerCase();
    final exponentParts = raw.split('e');
    final mantissa = exponentParts.first;
    final exponent = exponentParts.length == 2
        ? int.parse(exponentParts.last)
        : 0;
    final negative = mantissa.startsWith('-');
    final unsigned = mantissa.startsWith('-') || mantissa.startsWith('+')
        ? mantissa.substring(1)
        : mantissa;
    final decimalParts = unsigned.split('.');
    final whole = decimalParts.first;
    final fraction = decimalParts.length == 2 ? decimalParts.last : '';
    final digits = BigInt.parse('$whole$fraction');
    final decimalPlaces = fraction.length - exponent;
    final shift = 2 - decimalPlaces;

    BigInt magnitude;
    if (shift >= 0) {
      magnitude = digits * BigInt.from(10).pow(shift);
    } else {
      final divisor = BigInt.from(10).pow(-shift);
      final quotient = digits ~/ divisor;
      final remainder = digits.remainder(divisor);
      magnitude = quotient +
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
