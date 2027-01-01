import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/brazilian_quantity_parser.dart';

void main() {
  const parser = BrazilianQuantityParser();

  test('converts Brazilian kilometre decimals to integer metres', () {
    expect(parser.parseScaled('12,5', scale: 3), 12500);
    expect(parser.parseScaled('1.234,56', scale: 3), 1234560);
    expect(parser.parseScaled('1,234', scale: 3), 1234);
    expect(parser.parseScaled('1.234', scale: 3), 1234000);
  });

  test('parses whole minutes without floating point', () {
    expect(parser.parseScaled('45', scale: 0), 45);
    expect(parser.parseScaled('1.234', scale: 0), 1234);
    expect(parser.parseScaled('45,5', scale: 0), isNull);
  });

  test('rejects malformed grouping, excess precision and negatives', () {
    expect(parser.parseScaled('1.23.456', scale: 3), isNull);
    expect(parser.parseScaled('1,2345', scale: 3), isNull);
    expect(parser.parseScaled('-1,5', scale: 3), isNull);
    expect(parser.parseScaled('', scale: 3), isNull);
  });

  test('rejects unsupported scales', () {
    expect(() => parser.parseScaled('1', scale: -1), throwsArgumentError);
    expect(() => parser.parseScaled('1', scale: 7), throwsArgumentError);
  });
}
