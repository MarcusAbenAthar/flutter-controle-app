Warning: Package resolution error when reading "analysis_options.yaml" file for "test/data/ride_firestore_codec_test.dart":
Failed to resolve package URI "package:flutter_lints/flutter.yaml" in include at "/home/runner/work/flutter-controle-app/flutter-controle-app/fenix/analysis_options.yaml".
import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/data/ride_firestore_codec.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const codec = RideFirestoreCodec();

  Ride automaticRide({
    String? cycleId,
    String? id,
    String captureId = 'capture-1',
    String? appearanceId = 'appearance-1',
  }) => Ride(
    id: id ?? cycleId ?? 'ride-missing-cycle',
    platform: RidePlatform.uber,
    status: RideStatus.completed,
    createdAtUtcMs: 100000,
    updatedAtUtcMs: 200000,
    captureId: captureId,
    appearanceId: appearanceId,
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

  test('automatic ride rejects reused identity values', () {
    expect(
      () => codec.encode(
        automaticRide(cycleId: 'cycle-uuid-3', appearanceId: 'capture-1'),
      ),
      throwsArgumentError,
    );
    expect(
      () => codec.encode(automaticRide(cycleId: 'capture-1')),
      throwsArgumentError,
    );
    expect(
      () => codec.encode(
        automaticRide(cycleId: 'cycle-uuid-4', appearanceId: 'cycle-uuid-4'),
      ),
      throwsArgumentError,
    );
  });

  test('automatic ride ID cannot diverge from its cycle identity', () {
    expect(
      () => codec.encode(automaticRide(cycleId: 'cycle-uuid-2', id: 'ride-2')),
      throwsArgumentError,
    );
  });

  test('legacy automatic ride is preserved but held for explicit review', () {
    final legacy = codec.encode(automaticRide(cycleId: 'cycle-legacy'));
    legacy
      ..['schemaVersion'] = 1
      ..remove('captureId')
      ..remove('appearanceId')
      ..remove('cycleId');

    final decoded = codec.decode('cycle-legacy', legacy);

    expect(decoded.id, 'cycle-legacy');
    expect(decoded.status, RideStatus.completed);
    expect(decoded.finalFare, Money(2500));
    expect(decoded.tripDistanceMeters, 8000);
    expect(decoded.isAutomatic, isTrue);
    expect(decoded.adjustmentNeedsReview, isTrue);
    expect(decoded.valueConfirmed, isFalse);
    expect(decoded.evidenceCode, 'legacy_identity_requires_review');
    expect(decoded.contributesToConfirmedGross, isFalse);
  });

  test(
    'malformed current documents with reused appearance identity are rejected',
    () {
      final malformed = codec.encode(
        automaticRide(cycleId: 'cycle-identity-check'),
      )..['appearanceId'] = 'capture-1';

      expect(
        () => codec.decode('cycle-identity-check', malformed),
        throwsFormatException,
      );
    },
  );

  test('malformed current automatic documents are rejected', () {
    final malformed = codec.encode(automaticRide(cycleId: 'cycle-current'))
      ..remove('appearanceId');

    expect(
      () => codec.decode('cycle-current', malformed),
      throwsFormatException,
    );
  });
}
Formatted 1 file (1 changed) in 0.00 seconds.
