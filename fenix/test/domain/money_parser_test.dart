import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/money_parser.dart';

void main() {
  const parser = BrazilianMoneyParser();

  test('parses Brazilian currency and thousands groups', () {
    expect(parser.parse('R\$ 1.234,56')?.cents, 123456);
    expect(parser.parse('R\$ 1.234')?.cents, 123400);
    expect(parser.parse('1.234.567,89')?.cents, 123456789);
    expect(parser.parse('12,5')?.cents, 1250);
    expect(parser.parse('1234')?.cents, 123400);
  });

  test('does not reinterpret a thousands group as decimal cents', () {
    expect(parser.parse('R\$ 1.234')?.cents, isNot(123));
    expect(parser.parse('R\$ 1.234')?.cents, 123400);
  });

  test('rejects malformed or ambiguous input', () {
    expect(parser.parse('1.23.456,78'), isNull);
    expect(parser.parse('1,234'), isNull);
    expect(parser.parse('R\$'), isNull);
    expect(parser.parse('12 reais'), isNull);
  });

  test('rejects magnitudes that would overflow integer cents', () {
    expect(parser.parse('99999999999999999'), isNull);
    expect(parser.parse('-99999999999999999'), isNull);
    expect(parser.parse('90071992547409,91')?.cents, 9007199254740991);
  });

  test('supports negative adjustments explicitly', () {
    expect(parser.parse('-R\$ 12,34')?.cents, -1234);
  });
}
