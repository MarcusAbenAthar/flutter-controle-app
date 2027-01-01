import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/manual_ride_factory.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const factory = ManualRideFactory();

  test('creates a confirmed manual ride with explicit locality and timing', () {
    final ride = factory.create(
      id: 'manual-1',
      platform: RidePlatform.private,
      fare: const Money(12500),
      pickupDistanceMeters: 4000,
      tripDistanceMeters: 12000,
      durationSeconds: 1800,
      startedAt: DateTime.utc(2027, 1, 1, 10),
      finishedAt: DateTime.utc(2027, 1, 1, 10, 30),
      pickupLocality: const Locality(
        neighborhood: 'Centro',
        municipality: 'Campinas',
        stateCode: 'SP',
      ),
      destinationLocality: const Locality(
        neighborhood: 'Taquaral',
        municipality: 'Campinas',
        stateCode: 'SP',
      ),
    );

    expect(ride.status, RideStatus.completed);
    expect(ride.isAutomatic, isFalse);
    expect(ride.valueConfirmed, isTrue);
    expect(ride.contributesToConfirmedGross, isTrue);
    expect(ride.finalFare, const Money(12500));
    expect(ride.pickupDistanceMeters, 4000);
    expect(ride.tripDistanceMeters, 12000);
    expect(ride.actualDurationSeconds, 1800);
    expect(ride.pickupLocality?.neighborhood, 'Centro');
    expect(ride.destinationLocality?.neighborhood, 'Taquaral');
  });

  test('rejects incomplete or invalid financial and distance data', () {
    final started = DateTime.utc(2027, 1, 1, 10);
    final finished = DateTime.utc(2027, 1, 1, 10, 30);

    expect(
      () => factory.create(
        id: 'zero-fare',
        platform: RidePlatform.uber,
        fare: Money.zero,
        pickupDistanceMeters: 1000,
        tripDistanceMeters: 10000,
        durationSeconds: 1800,
        startedAt: started,
        finishedAt: finished,
      ),
      throwsArgumentError,
    );
    expect(
      () => factory.create(
        id: 'zero-trip',
        platform: RidePlatform.uber,
        fare: const Money(2500),
        pickupDistanceMeters: 1000,
        tripDistanceMeters: 0,
        durationSeconds: 1800,
        startedAt: started,
        finishedAt: finished,
      ),
      throwsArgumentError,
    );
  });

  test('rejects a partial locality instead of storing ambiguous geography', () {
    expect(
      () => factory.create(
        id: 'invalid-locality',
        platform: RidePlatform.uber,
        fare: const Money(2500),
        pickupDistanceMeters: 1000,
        tripDistanceMeters: 10000,
        durationSeconds: 1800,
        startedAt: DateTime.utc(2027, 1, 1, 10),
        finishedAt: DateTime.utc(2027, 1, 1, 10, 30),
        pickupLocality: const Locality(
          neighborhood: 'Centro',
          municipality: '',
          stateCode: 'SP',
        ),
      ),
      throwsArgumentError,
    );
  });
}
