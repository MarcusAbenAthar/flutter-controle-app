import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/finance.dart';
import 'package:controle_fenix/src/domain/money.dart';

void main() {
  const settings = DriverSettings(
    vehicleCostPerWeek: Money(93500),
    distanceBudgetPerWeekMeters: 1500000,
    fuelPricePerLitre: Money(370),
    consumptionMilliKmPerLitre: 10000,
    dailyNetTarget: Money(30000),
    vehiclePaymentWeekday: DateTime.monday,
  );

  test('cost per km derives from each driver configuration', () {
    const calculator = FinancialCalculator();
    expect(calculator.vehicleCostRateScaled(settings), 623333);
    expect(calculator.fuelCostRateScaled(settings), 370000);
  });

  test('app R per km uses app trip distance, not odometer distance', () {
    const day = DailyLedger(
      appGrossConfirmed: Money(12600),
      privateAndBonusIncome: Money(5000),
      fuelExpense: Money(3000),
      foodExpense: Money(500),
      otherExpense: Money(0),
      odometerDistanceMeters: 196400,
      appTripDistanceMeters: 100000,
      manualDistance: false,
    );
    const calculator = FinancialCalculator();
    expect(calculator.appRevenueRateScaled(day), 1260000);
    expect(day.gross.cents, 17600);
    expect(day.net.cents, 14100);
  });

  test('incomplete day is excluded from margin, not rewritten as zero', () {
    const day = DailyLedger(
      appGrossConfirmed: Money(10000),
      privateAndBonusIncome: Money(0),
      fuelExpense: Money(1000),
      foodExpense: Money(0),
      otherExpense: Money(0),
      odometerDistanceMeters: 0,
      appTripDistanceMeters: 5000,
      manualDistance: false,
    );
    expect(const FinancialCalculator().marginBasisPoints(day), isNull);
  });

  test('invalid or zero denominators are rejected', () {
    const invalid = DriverSettings(
      vehicleCostPerWeek: Money(93500),
      distanceBudgetPerWeekMeters: 0,
      fuelPricePerLitre: Money(370),
      consumptionMilliKmPerLitre: 10000,
      dailyNetTarget: Money(30000),
      vehiclePaymentWeekday: 1,
    );
    expect(
      () => const FinancialCalculator().totalCostRateScaled(invalid),
      throwsArgumentError,
    );
  });
}
