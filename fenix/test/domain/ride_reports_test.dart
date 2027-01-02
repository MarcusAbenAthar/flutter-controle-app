import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/ride_reports.dart';
import 'package:controle_fenix/src/domain/trip.dart';

Ride _ride({
  required String id,
  required RidePlatform platform,
  required DateTime finishedAt,
  int fareCents = 2500,
  int pickupMeters = 2000,
  int tripMeters = 8000,
  int actualSeconds = 1800,
  int estimatedSeconds = 0,
  bool confirmed = true,
}) {
  return Ride(
    id: id,
    platform: platform,
    status: RideStatus.completed,
    createdAtUtcMs: finishedAt
        .subtract(const Duration(minutes: 5))
        .millisecondsSinceEpoch,
    updatedAtUtcMs: finishedAt.millisecondsSinceEpoch,
    finishedAtUtcMs: finishedAt.millisecondsSinceEpoch,
    captureId: 'capture-$id',
    finalFare: Money(fareCents),
    pickupDistanceMeters: pickupMeters,
    tripDistanceMeters: tripMeters,
    actualDurationSeconds: actualSeconds,
    estimatedDurationSeconds: estimatedSeconds,
    valueConfirmed: confirmed,
  );
}

void main() {
  final now = DateTime(2027, 1, 1, 12);

  test('today period uses completion date and excludes unconfirmed rides', () {
    final summary = RideReportSummary.calculate(
      rides: [
        _ride(
          id: 'today',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2027, 1, 1, 8),
        ),
        _ride(
          id: 'yesterday',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2026, 12, 31, 23, 59),
        ),
        _ride(
          id: 'review',
          platform: RidePlatform.ninetyNine,
          finishedAt: DateTime(2027, 1, 1, 9),
          confirmed: false,
        ),
        _ride(
          id: 'future',
          platform: RidePlatform.private,
          finishedAt: DateTime(2027, 1, 1, 13),
        ),
      ],
      now: now,
      period: RideReportPeriod.today,
    );

    expect(summary.overall.rideCount, 1);
    expect(summary.overall.gross, const Money(2500));
    expect(summary.byPlatform.keys, [RidePlatform.uber]);
  });

  test('seven and thirty day periods include their calendar boundaries', () {
    final rides = [
      _ride(
        id: 'seven-boundary',
        platform: RidePlatform.uber,
        finishedAt: DateTime(2026, 12, 26),
      ),
      _ride(
        id: 'outside-seven',
        platform: RidePlatform.uber,
        finishedAt: DateTime(2026, 12, 25, 23, 59),
      ),
      _ride(
        id: 'thirty-boundary',
        platform: RidePlatform.ninetyNine,
        finishedAt: DateTime(2026, 12, 3),
      ),
      _ride(
        id: 'outside-thirty',
        platform: RidePlatform.ninetyNine,
        finishedAt: DateTime(2026, 12, 2, 23, 59),
      ),
    ];

    final sevenDays = RideReportSummary.calculate(
      rides: rides,
      now: now,
      period: RideReportPeriod.lastSevenDays,
    );
    final thirtyDays = RideReportSummary.calculate(
      rides: rides,
      now: now,
      period: RideReportPeriod.lastThirtyDays,
    );

    expect(sevenDays.overall.rideCount, 1);
    // A corrida fora dos sete dias continua dentro dos trinta.
    expect(thirtyDays.overall.rideCount, 3);
  });

  test(
    'summary separates platforms and computes trip and total route rates',
    () {
      final summary = RideReportSummary.calculate(
        rides: [
          _ride(
            id: 'uber',
            platform: RidePlatform.uber,
            finishedAt: DateTime(2027, 1, 1, 8),
          ),
          _ride(
            id: '99',
            platform: RidePlatform.ninetyNine,
            finishedAt: DateTime(2027, 1, 1, 9),
            fareCents: 4000,
            pickupMeters: 3000,
            tripMeters: 7000,
            actualSeconds: 0,
            estimatedSeconds: 1200,
          ),
        ],
        now: now,
        period: RideReportPeriod.allTime,
      );

      expect(summary.overall.rideCount, 2);
      expect(summary.overall.gross, const Money(6500));
      expect(summary.overall.tripDistanceMeters, 15000);
      expect(summary.overall.totalDistanceMeters, 20000);
      expect(summary.overall.durationSeconds, 3000);
      expect(summary.overall.revenuePerTripKm, const Money(433));
      expect(summary.overall.revenuePerTotalKm, const Money(325));
      expect(summary.byPlatform[RidePlatform.uber]?.rideCount, 1);
      expect(
        summary.byPlatform[RidePlatform.ninetyNine]?.gross,
        const Money(4000),
      );
    },
  );

  test('private ride income stays outside app-platform gross', () {
    final summary = RideReportSummary.calculate(
      rides: [
        _ride(
          id: 'uber-app',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2027, 1, 1, 8),
          fareCents: 2500,
        ),
        _ride(
          id: 'private',
          platform: RidePlatform.private,
          finishedAt: DateTime(2027, 1, 1, 9),
          fareCents: 9000,
        ),
      ],
      now: now,
      period: RideReportPeriod.allTime,
    );

    expect(summary.overall.gross, const Money(2500));
    expect(summary.overall.rideCount, 1);
    expect(summary.privateRides.gross, const Money(9000));
    expect(summary.privateRides.rideCount, 1);
    expect(summary.byPlatform[RidePlatform.private]?.gross, const Money(9000));
  });
}
