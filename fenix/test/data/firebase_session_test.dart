import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/data/ride_firestore_codec.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const codec = RideFirestoreCodec();

  Ride sampleRide() {
    return const Ride(
      id: 'ride-123',
      platform: RidePlatform.uber,
      status: RideStatus.completed,
      createdAtUtcMs: 1000,
      updatedAtUtcMs: 2000,
      captureId: 'capture-456',
      appearanceId: 'appearance-789',
      cycleId: 'ride-123',
      isAutomatic: true,
      offeredFare: Money(2500),
      finalFare: Money(2700),
      pickupDistanceMeters: 1200,
      tripDistanceMeters: 8300,
      estimatedDurationSeconds: 900,
      actualDurationSeconds: 960,
      valueConfirmed: true,
      pickupLocality: Locality(
        neighborhood: 'Centro',
        municipality: 'Campinas',
        stateCode: 'SP',
      ),
      destinationLocality: Locality(
        neighborhood: 'Taquaral',
        municipality: 'Campinas',
        stateCode: 'SP',
      ),
    );
  }

  test('ride codec round-trips exact financial and locality fields', () {
    final ride = sampleRide();
    final encoded = codec.encode(ride);
    final decoded = codec.decode(ride.id, encoded);

    expect(decoded.id, ride.id);
    expect(decoded.offeredFare.cents, 2500);
    expect(decoded.finalFare.cents, 2700);
    expect(decoded.tripDistanceMeters, 8300);
    expect(decoded.pickupLocality?.municipality, 'Campinas');
    expect(decoded.destinationLocality?.neighborhood, 'Taquaral');
    expect(decoded.contributesToConfirmedGross, isTrue);
  });

  test('ride payload has an allowlist shape with no passenger PII keys', () {
    final encoded = codec.encode(sampleRide());
    expect(encoded.keys, isNot(contains('passengerName')));
    expect(encoded.keys, isNot(contains('phone')));
    expect(encoded.keys, isNot(contains('fullAddress')));
    expect(encoded.keys, contains('pickupLocality'));
    expect(encoded.keys, contains('destinationLocality'));
  });

  test('automatic ride without capture identity is rejected', () {
    final ride = sampleRide().copyWith();
    final invalid = Ride(
      id: ride.id,
      platform: ride.platform,
      status: ride.status,
      createdAtUtcMs: ride.createdAtUtcMs,
      updatedAtUtcMs: ride.updatedAtUtcMs,
      captureId: '',
      isAutomatic: true,
    );
    expect(() => codec.encode(invalid), throwsArgumentError);
  });

  test('mismatched document ID is rejected on decode', () {
    expect(
      () => codec.decode('different-id', codec.encode(sampleRide())),
      throwsFormatException,
    );
  });
}
