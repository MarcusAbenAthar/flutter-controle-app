import 'money.dart';

class DriverSettings {
  const DriverSettings({
    required this.vehicleCostPerWeek,
    required this.distanceBudgetPerWeekMeters,
    required this.fuelPricePerLitre,
    this.valuePerMinute = Money.zero,
    required this.consumptionMilliKmPerLitre,
    required this.dailyNetTarget,
    required this.vehiclePaymentWeekday,
  });

  final Money vehicleCostPerWeek;
  final int distanceBudgetPerWeekMeters;
  final Money fuelPricePerLitre;
  final Money valuePerMinute;

  /// 10 km/L is represented as 10000 milli-km/L.
  final int consumptionMilliKmPerLitre;
  final Money dailyNetTarget;

  /// DateTime weekday convention: Monday=1 ... Sunday=7.
  final int vehiclePaymentWeekday;

  void validate() {
    if (vehicleCostPerWeek.isNegative ||
        distanceBudgetPerWeekMeters <= 0 ||
        fuelPricePerLitre.isNegative ||
        valuePerMinute.isNegative ||
        consumptionMilliKmPerLitre <= 0 ||
        dailyNetTarget.isNegative ||
        vehiclePaymentWeekday < 1 ||
        vehiclePaymentWeekday > 7) {
      throw ArgumentError('Invalid driver financial settings');
    }
  }
}

class DailyLedger {
  const DailyLedger({
    required this.appGrossConfirmed,
    required this.privateAndBonusIncome,
    required this.fuelExpense,
    required this.foodExpense,
    required this.otherExpense,
    required this.odometerDistanceMeters,
    required this.appTripDistanceMeters,
    required this.manualDistance,
  });

  final Money appGrossConfirmed;
  final Money privateAndBonusIncome;
  final Money fuelExpense;
  final Money foodExpense;
  final Money otherExpense;
  final int odometerDistanceMeters;
  final int appTripDistanceMeters;
  final bool manualDistance;

  bool get isOperationallyComplete => odometerDistanceMeters > 0;
  Money get gross => appGrossConfirmed + privateAndBonusIncome;
  Money get expenses => fuelExpense + foodExpense + otherExpense;
  Money get net => gross - expenses;
}

class FinancialCalculator {
  const FinancialCalculator();

  /// Integer division rounded half away from zero, matching [Money].
  /// Truncation here would systematically understate cost and margin.
  static int _divideRounded(int numerator, int denominator) {
    final quotient = numerator ~/ denominator;
    final remainder = numerator.remainder(denominator);
    if (remainder.abs() * 2 >= denominator) {
      return quotient + (numerator.isNegative ? -1 : 1);
    }
    return quotient;
  }

  /// Returns 1/10000 of a cent per km.
  int vehicleCostRateScaled(DriverSettings settings) {
    settings.validate();
    return _divideRounded(
      settings.vehicleCostPerWeek.cents * 10000000,
      settings.distanceBudgetPerWeekMeters,
    );
  }

  int fuelCostRateScaled(DriverSettings settings) {
    settings.validate();
    return _divideRounded(
      settings.fuelPricePerLitre.cents * 10000000,
      settings.consumptionMilliKmPerLitre,
    );
  }

  int totalCostRateScaled(DriverSettings settings) {
    return vehicleCostRateScaled(settings) + fuelCostRateScaled(settings);
  }

  /// App revenue per app km; never divides by total odometer km.
  int appRevenueRateScaled(DailyLedger day) {
    if (day.appTripDistanceMeters <= 0) return 0;
    return _divideRounded(
      day.appGrossConfirmed.cents * 10000000,
      day.appTripDistanceMeters,
    );
  }

  /// Only complete days participate in operational margin metrics.
  int? marginBasisPoints(DailyLedger day) {
    if (!day.isOperationallyComplete || !day.gross.isPositive) return null;
    return _divideRounded(day.net.cents * 10000, day.gross.cents);
  }

  Money projectedVehicleCostForDistance(
    DriverSettings settings,
    int distanceMeters,
  ) {
    if (distanceMeters < 0) {
      throw ArgumentError.value(distanceMeters, 'distanceMeters');
    }
    final scaledRate = totalCostRateScaled(settings);
    final cents = _divideRounded(scaledRate * distanceMeters, 10000000);
    return Money(cents);
  }
}
