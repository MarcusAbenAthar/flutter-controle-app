import 'money.dart';

/// Derived ride metrics. Rates are rounded to the nearest cent per kilometre.
class RideMetrics {
  const RideMetrics._();

  static int getTotalDistanceMeters({
    required int pickupDistanceMeters,
    required int tripDistanceMeters,
  }) {
    if (pickupDistanceMeters < 0 || tripDistanceMeters < 0) {
      throw ArgumentError('Ride distances cannot be negative.');
    }
    return pickupDistanceMeters + tripDistanceMeters;
  }

  static Money? farePerKm({
    required Money fare,
    required int distanceMeters,
  }) {
    if (!fare.isPositive || distanceMeters <= 0) return null;
    return Money((fare.cents * 1000 + distanceMeters ~/ 2) ~/ distanceMeters);
  }
}
