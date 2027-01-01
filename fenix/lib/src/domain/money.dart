/// Monetary value represented only as integer cents.
extension type const Money(int cents) {
  static const zero = Money(0);

  Money operator +(Money other) => Money(cents + other.cents);
  Money operator -(Money other) => Money(cents - other.cents);
  Money operator -() => Money(-cents);

  bool get isNegative => cents < 0;
  bool get isPositive => cents > 0;
  bool get isZero => cents == 0;

  /// Converts a decimal amount to cents using half-away-from-zero.
  factory Money.fromDecimal(num value) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Must be finite');
    }
    final scaled = value * 100;
    final rounded = scaled.isNegative
        ? (scaled - 0.5).ceil()
        : (scaled + 0.5).floor();
    return Money(rounded);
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
