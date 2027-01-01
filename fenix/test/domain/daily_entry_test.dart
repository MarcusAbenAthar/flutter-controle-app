import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/money.dart';

void main() {
  DailyEntry sample({
    String date = '2027-01-01',
    int odometer = 120000,
    int appDistance = 45000,
    bool manual = false,
  }) => DailyEntry(
        date: date,
        appGross: Money(25000),
        privateAndBonusIncome: Money(5000),
        fuelExpense: Money(8000),
        foodExpense: Money(2500),
        otherExpense: Money(1000),
        odometerDistanceMeters: odometer,
        appTripDistanceMeters: appDistance,
        manualDistance: manual,
      );

  test('keeps app gross separate from private/bonus and expenses', () {
    final day = sample();
    expect(day.gross.cents, 30000);
    expect(day.expenses.cents, 11500);
    expect(day.net.cents, 18500);
  });

  test('does not mark a zero-odometer day operationally complete', () {
    expect(sample(odometer: 0).isOperationallyComplete, isFalse);
  });

  test('manual odometer flag is retained independently', () {
    expect(sample(manual: true).manualDistance, isTrue);
  });

  test('rejects invalid dates and implausible distances', () {
    expect(() => sample(date: '2027-02-30').validate(), throwsArgumentError);
    expect(() => sample(odometer: 2000001).validate(), throwsArgumentError);
    expect(() => sample(appDistance: -1).validate(), throwsArgumentError);
  });
}
