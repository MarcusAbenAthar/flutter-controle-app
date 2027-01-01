import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/money.dart';

void main() {
  test('validates closing count and distance', () {
    const closing = DayClosing(
      date: '2027-01-01',
      finalOdometerMeters: 150000,
      confirmedAppGross: Money(32000),
      rideCount: 12,
    );
    expect(() => closing.validate(), returnsNormally);
    const invalid = DayClosing(
      date: '2027-01-01',
      finalOdometerMeters: -1,
      confirmedAppGross: Money(32000),
      rideCount: 12,
    );
    expect(() => invalid.validate(), throwsArgumentError);
    const invalidDate = DayClosing(
      date: '2027-02-30',
      finalOdometerMeters: 150000,
      confirmedAppGross: Money(32000),
      rideCount: 12,
    );
    expect(() => invalidDate.validate(), throwsArgumentError);
  });
}
