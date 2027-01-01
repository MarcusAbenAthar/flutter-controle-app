import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/ride_metrics.dart';

void main() {
  test('total route distance includes pickup and trip distance', () {
    expect(
      RideMetrics.getTotalDistanceMeters(
        pickupDistanceMeters: 3500,
        tripDistanceMeters: 12500,
      ),
      16000,
    );
  });

  test('fare per kilometre uses integer cents and rounds to nearest cent', () {
    expect(
      RideMetrics.farePerKm(
        fare: const Money(2500),
        distanceMeters: 10000,
      ),
      const Money(2500),
    );
    expect(
      RideMetrics.farePerKm(
        fare: const Money(2500),
        distanceMeters: 15000,
      ),
      const Money(1667),
    );
  });

  test('missing fare or distance has no rate', () {
    expect(
      RideMetrics.farePerKm(
        fare: Money.zero,
        distanceMeters: 10000,
      ),
      isNull,
    );
    expect(
      RideMetrics.farePerKm(
        fare: const Money(1000),
        distanceMeters: 0,
      ),
      isNull,
    );
  });

  test('negative distance is rejected', () {
    expect(
      () => RideMetrics.getTotalDistanceMeters(
        pickupDistanceMeters: -1,
        tripDistanceMeters: 1000,
      ),
      throwsArgumentError,
    );
  });
}
