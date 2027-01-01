import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/data/ride_firestore_codec.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const codec = RideFirestoreCodec();

  Ride automaticRide({String? cycleId, String? id}) => Ride(
    id: id ?? cycleId ?? 'ride-missing-cycle',
    platform: RidePlatform.uber,
    status: RideStatus.completed,
    createdAtUtcMs: 100000,
    updatedAtUtcMs: 200000,
    captureId: 'capture-1',
    appearanceId: 'appearance-1',
    cycleId: cycleId,
    isAutomatic: true,
    finalFare: Money(2500),
    tripDistanceMeters: 8000,
    valueConfirmed: true,
  );

  test(
    'automatic ride persists separate capture, appearance and cycle IDs',
    () {
      final ride = automaticRide(cycleId: 'cycle-uuid-1');
      final encoded = codec.encode(ride);
      expect(encoded['captureId'], 'capture-1');
      expect(encoded['appearanceId'], 'appearance-1');
      expect(encoded['cycleId'], 'cycle-uuid-1');
      expect(encoded['id'], 'cycle-uuid-1');

      final decoded = codec.decode('cycle-uuid-1', encoded);
      expect(decoded.captureId, 'capture-1');
      expect(decoded.appearanceId, 'appearance-1');
      expect(decoded.cycleId, 'cycle-uuid-1');
      expect(decoded.contributesToConfirmedGross, isTrue);
    },
  );

  test('automatic ride without a cycle identity cannot be persisted', () {
    expect(() => codec.encode(automaticRide()), throwsArgumentError);
  });

  test('automatic ride ID cannot diverge from its cycle identity', () {
    expect(
      () => codec.encode(automaticRide(cycleId: 'cycle-uuid-2', id: 'ride-2')),
      throwsArgumentError,
    );
  });
}
