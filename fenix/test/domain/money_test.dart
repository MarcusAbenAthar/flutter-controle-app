import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/money.dart';

void main() {
  test('money storage is integer cents and round-trips', () {
    const value = Money(123456);
    expect(Money.fromStorage(value.toStorage()), value);
  });

  test('decimal conversion rounds half away from zero', () {
    expect(Money.fromDecimal(1.005).cents, 101);
    expect(Money.fromDecimal(-1.005).cents, -101);
    expect(Money.fromDecimal(1.0049).cents, 100);
    expect(Money.fromDecimal(1e-3).cents, 0);
  });

  test('rejects non-finite and malformed values', () {
    expect(() => Money.fromDecimal(double.nan), throwsArgumentError);
    expect(() => Money.fromStorage('12.34'), throwsFormatException);
  });
}
