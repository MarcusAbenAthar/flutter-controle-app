import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/finance.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/private_fare_calculator.dart';

void main() {
  const settings = DriverSettings(
    vehicleCostPerWeek: Money(93500),
    distanceBudgetPerWeekMeters: 1500000,
    fuelPricePerLitre: Money(370),
    valuePerMinute: Money(50),
    consumptionMilliKmPerLitre: 10000,
    dailyNetTarget: Money(30000),
    vehiclePaymentWeekday: DateTime.monday,
  );

  test('breaks a private quote into distance, time, tolls and extra', () {
    final quote = const PrivateFareCalculator().calculate(
      settings: settings,
      distanceMeters: 100000,
      durationSeconds: 3600,
      outboundTolls: Money(1200),
      returnTolls: Money(800),
      includeReturnTolls: true,
      additional: Money(500),
    );

    expect(quote.distanceCost, Money(9933));
    expect(quote.timeCost, Money(3000));
    expect(quote.appliedReturnTolls, Money(800));
    expect(quote.price, Money(15433));
    expect(quote.pricePerKm, Money(154));
  });

  test('does not charge return tolls when return is disabled', () {
    final quote = const PrivateFareCalculator().calculate(
      settings: settings,
      distanceMeters: 100000,
      durationSeconds: 3600,
      outboundTolls: Money(1200),
      returnTolls: Money(800),
      includeReturnTolls: false,
      additional: Money(500),
    );

    expect(quote.appliedReturnTolls, Money.zero);
    expect(quote.price, Money(14633));
  });

  test('rejects missing distance, invalid duration and negative charges', () {
    const calculator = PrivateFareCalculator();

    expect(
      () => calculator.calculate(
        settings: settings,
        distanceMeters: 0,
        durationSeconds: 60,
        outboundTolls: Money.zero,
        returnTolls: Money.zero,
        includeReturnTolls: true,
        additional: Money.zero,
      ),
      throwsArgumentError,
    );
    expect(
      () => calculator.calculate(
        settings: settings,
        distanceMeters: 1000,
        durationSeconds: 86401,
        outboundTolls: Money.zero,
        returnTolls: Money.zero,
        includeReturnTolls: true,
        additional: Money.zero,
      ),
      throwsArgumentError,
    );
    expect(
      () => calculator.calculate(
        settings: settings,
        distanceMeters: 1000,
        durationSeconds: 60,
        outboundTolls: Money(-1),
        returnTolls: Money.zero,
        includeReturnTolls: true,
        additional: Money.zero,
      ),
      throwsArgumentError,
    );
  });
}
