Warning: Package resolution error when reading "analysis_options.yaml" file for "test/domain/trip_invariants_test.dart":
Failed to resolve package URI "package:flutter_lints/flutter.yaml" in include at "/home/runner/work/flutter-controle-app/flutter-controle-app/fenix/analysis_options.yaml".
import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  Ride ride({
    RideStatus status = RideStatus.completed,
    bool automatic = true,
    String captureId = 'cap-1',
    String appearanceId = 'app-1',
    String cycleId = 'cycle-1',
    bool confirmed = true,
    bool review = false,
    int km = 10000,
  }) {
    return Ride(
      id: 'ride-1',
      platform: RidePlatform.uber,
      status: status,
      createdAtUtcMs: 100,
      updatedAtUtcMs: 200,
      captureId: captureId,
      appearanceId: appearanceId,
      cycleId: cycleId,
      isAutomatic: automatic,
      finalFare: const Money(2500),
      tripDistanceMeters: km,
      valueConfirmed: confirmed,
      adjustmentNeedsReview: review,
      startedAtUtcMs: 1000,
      finishedAtUtcMs: 2000,
    );
  }

  test('automated completed ride requires all three identities', () {
    expect(ride().contributesToConfirmedGross, isTrue);
    expect(ride(captureId: '').contributesToConfirmedGross, isFalse);
    expect(ride(appearanceId: '').contributesToConfirmedGross, isFalse);
    expect(ride(cycleId: '').contributesToConfirmedGross, isFalse);
  });

  test('automatic identities must be distinct, not merely non-empty', () {
    expect(ride(captureId: 'app-1').contributesToConfirmedGross, isFalse);
    expect(ride(appearanceId: 'cap-1').contributesToConfirmedGross, isFalse);
    expect(ride(cycleId: 'cap-1').contributesToConfirmedGross, isFalse);
    expect(ride(cycleId: 'app-1').contributesToConfirmedGross, isFalse);
    expect(ride(captureId: 'cap-1 ').contributesToConfirmedGross, isFalse);
    expect(ride(appearanceId: 'app-1 ').contributesToConfirmedGross, isFalse);
  });

  test('manual completed ride does not require capture id', () {
    expect(
      ride(automatic: false, captureId: '').contributesToConfirmedGross,
      isTrue,
    );
  });

  test(
    'cancelled, unconfirmed, zero-km and review rides stay out of gross',
    () {
      expect(
        ride(status: RideStatus.cancelled).contributesToConfirmedGross,
        isFalse,
      );
      expect(ride(confirmed: false).contributesToConfirmedGross, isFalse);
      expect(ride(km: 0).contributesToConfirmedGross, isFalse);
      expect(ride(review: true).contributesToConfirmedGross, isFalse);
    },
  );

  test('copyWith preserves start and finish timestamps', () {
    final copied = ride().copyWith(status: RideStatus.review);
    expect(copied.startedAtUtcMs, 1000);
    expect(copied.finishedAtUtcMs, 2000);
    final finished = ride().copyWith(finishedAtUtcMs: 3000);
    expect(finished.startedAtUtcMs, 1000);
    expect(finished.finishedAtUtcMs, 3000);
  });
}
Formatted 1 file (1 changed) in 0.00 seconds.
