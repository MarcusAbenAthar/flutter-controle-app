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

  test('rates and projected cost round half away from zero', () {
    const calculator = FinancialCalculator();
    // 1 cent over 3 m/week: 10000000/3 = 3333333.33 -> 3333333.
    // 2 cents over 3 m/week: 20000000/3 = 6666666.67 -> 6666667,
    // where truncation would understate the rate by one scaled unit.
    const twoCents = DriverSettings(
      vehicleCostPerWeek: Money(2),
      distanceBudgetPerWeekMeters: 3,
      fuelPricePerLitre: Money(0),
      consumptionMilliKmPerLitre: 10000,
      dailyNetTarget: Money(0),
      vehiclePaymentWeekday: 1,
    );
    expect(calculator.vehicleCostRateScaled(twoCents), 6666667);
    // Projected cost: rate 993333 scaled over 1500 m is 148.99995 cents,
    // which rounds to 149 instead of truncating to 148.
    expect(
      calculator.projectedVehicleCostForDistance(settings, 1500).cents,
      149,
    );
  });

  test('negative margin rounds away from zero, not toward it', () {
    const day = DailyLedger(
      appGrossConfirmed: Money(300),
      privateAndBonusIncome: Money(0),
      fuelExpense: Money(400),
      foodExpense: Money(0),
      otherExpense: Money(0),
      odometerDistanceMeters: 1000,
      appTripDistanceMeters: 1000,
      manualDistance: false,
    );
    // Net -100 over gross 300 = -3333.33 bp -> -3333.
    expect(const FinancialCalculator().marginBasisPoints(day), -3333);
    const worse = DailyLedger(
      appGrossConfirmed: Money(300),
      privateAndBonusIncome: Money(0),
      fuelExpense: Money(500),
      foodExpense: Money(0),
      otherExpense: Money(0),
      odometerDistanceMeters: 1000,
      appTripDistanceMeters: 1000,
      manualDistance: false,
    );
    // Net -200 over gross 300 = -6666.67 bp -> -6667, not -6666.
    expect(const FinancialCalculator().marginBasisPoints(worse), -6667);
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
