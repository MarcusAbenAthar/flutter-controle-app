import 'finance.dart';
import 'money.dart';

/// Auditable breakdown of a private-trip quote.
class PrivateFareQuote {
  const PrivateFareQuote({
    required this.distanceMeters,
    required this.durationSeconds,
    required this.distanceCost,
    required this.timeCost,
    required this.outboundTolls,
    required this.returnTolls,
    required this.includeReturnTolls,
    required this.additional,
  });

  final int distanceMeters;
  final int durationSeconds;
  final Money distanceCost;
  final Money timeCost;
  final Money outboundTolls;
  final Money returnTolls;
  final bool includeReturnTolls;
  final Money additional;

  Money get appliedReturnTolls =>
      includeReturnTolls ? returnTolls : Money.zero;

  Money get price =>
      distanceCost + timeCost + outboundTolls + appliedReturnTolls + additional;

  /// Rounded cents per kilometre; zero when distance is absent.
  Money get pricePerKm {
    if (distanceMeters <= 0) return Money.zero;
    return Money(
      (price.cents * 1000 + distanceMeters ~/ 2) ~/ distanceMeters,
    );
  }
}

/// Pure private-fare calculation. Routing and toll discovery are external
/// concerns; this calculator receives their verified numeric results.
class PrivateFareCalculator {
  const PrivateFareCalculator();

  PrivateFareQuote calculate({
    required DriverSettings settings,
    required int distanceMeters,
    required int durationSeconds,
    required Money outboundTolls,
    required Money returnTolls,
    required bool includeReturnTolls,
    required Money additional,
  }) {
    settings.validate();
    if (distanceMeters <= 0 || distanceMeters > 2000000) {
      throw ArgumentError.value(distanceMeters, 'distanceMeters');
    }
    if (durationSeconds < 0 || durationSeconds > 86400) {
      throw ArgumentError.value(durationSeconds, 'durationSeconds');
    }
    if (outboundTolls.isNegative ||
        returnTolls.isNegative ||
        additional.isNegative) {
      throw ArgumentError('Tolls and additional amount cannot be negative.');
    }

    final distanceCost = const FinancialCalculator()
        .projectedVehicleCostForDistance(settings, distanceMeters);
    final timeCost = Money(
      (settings.valuePerMinute.cents * durationSeconds + 30) ~/ 60,
    );

    return PrivateFareQuote(
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      distanceCost: distanceCost,
      timeCost: timeCost,
      outboundTolls: outboundTolls,
      returnTolls: returnTolls,
      includeReturnTolls: includeReturnTolls,
      additional: additional,
    );
  }
}
