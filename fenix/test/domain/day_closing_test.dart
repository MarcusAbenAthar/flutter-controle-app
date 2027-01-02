import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

Ride _ride({
  required String id,
  required RidePlatform platform,
  required DateTime finishedAt,
  int fareCents = 2500,
  int pickupMeters = 1500,
  int tripMeters = 8500,
  bool confirmed = true,
}) => Ride(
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
  valueConfirmed: confirmed,
);

DailyEntry _entry({
  int appGross = 0,
  int privateIncome = 0,
  int fuel = 8000,
  int food = 2500,
  int other = 1000,
}) => DailyEntry(
  date: '2027-01-01',
  appGross: Money(appGross),
  privateAndBonusIncome: Money(privateIncome),
  fuelExpense: Money(fuel),
  foodExpense: Money(food),
  otherExpense: Money(other),
  odometerDistanceMeters: 45000,
  appTripDistanceMeters: 30000,
  manualDistance: true,
);

void main() {
  test('validates closing count and odometer', () {
    const closing = DayClosing(
      date: '2027-01-01',
      finalOdometerMeters: 150000,
      confirmedAppGross: Money(32000),
      rideCount: 12,
    );
    expect(() => closing.validate(), returnsNormally);

    const invalid = DayClosing(
      date: '2027-01-01',
      finalOdometerMeters: -1,
      confirmedAppGross: Money(32000),
      rideCount: 12,
    );
    expect(() => invalid.validate(), throwsArgumentError);

    const invalidDate = DayClosing(
      date: '2027-02-30',
      finalOdometerMeters: 150000,
      confirmedAppGross: Money(32000),
      rideCount: 12,
    );
    expect(() => invalidDate.validate(), throwsArgumentError);
  });

  test('reconciles app and private rides with expenses exactly once', () {
    final preview = DayClosing.reconcile(
      date: '2027-01-01',
      finalOdometerMeters: 150000,
      now: DateTime(2027, 1, 1, 12),
      rides: [
        _ride(
          id: 'uber',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2027, 1, 1, 8),
          fareCents: 25000,
        ),
        _ride(
          id: 'private',
          platform: RidePlatform.private,
          finishedAt: DateTime(2027, 1, 1, 9),
          fareCents: 9000,
        ),
      ],
      entry: _entry(),
    );

    expect(preview.closing.confirmedAppGross, const Money(25000));
    expect(preview.closing.confirmedPrivateGross, const Money(9000));
    expect(preview.closing.expenses, const Money(11500));
    expect(preview.closing.gross, const Money(34000));
    expect(preview.closing.netResult, const Money(22500));
    expect(preview.closing.rideCount, 2);
    expect(preview.closing.totalRideDistanceMeters, 20000);
    expect(preview.closing.appTripDistanceMeters, 8500);
    expect(preview.canFinalize, isTrue);
  });

  test('excludes unconfirmed, cancelled, future and other-day rides', () {
    final preview = DayClosing.reconcile(
      date: '2027-01-01',
      finalOdometerMeters: 150000,
      now: DateTime(2027, 1, 1, 12),
      rides: [
        _ride(
          id: 'valid',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2027, 1, 1, 8),
        ),
        _ride(
          id: 'unconfirmed',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2027, 1, 1, 9),
          confirmed: false,
        ),
        _ride(
          id: 'yesterday',
          platform: RidePlatform.uber,
          finishedAt: DateTime(2026, 12, 31, 23, 59),
        ),
        _ride(
          id: 'future',
          platform: RidePlatform.private,
          finishedAt: DateTime(2027, 1, 1, 23, 59),
        ),
      ],
      entry: null,
    );

    expect(preview.closing.rideCount, 1);
    expect(preview.closing.gross, const Money(2500));
    expect(preview.closing.expenses, Money.zero);
  });

  test(
    'deduplicates ride IDs and flags legacy income instead of adding it',
    () {
      final ride = _ride(
        id: 'same-id',
        platform: RidePlatform.uber,
        finishedAt: DateTime(2027, 1, 1, 8),
        fareCents: 25000,
      );
      final preview = DayClosing.reconcile(
        date: '2027-01-01',
        finalOdometerMeters: 150000,
        rides: [ride, ride],
        entry: _entry(appGross: 25000, privateIncome: 9000),
        appLegacyIncomeResolution: LegacyIncomeResolution.confirmedDuplicate,
        privateLegacyIncomeResolution:
            LegacyIncomeResolution.confirmedDuplicate,
      );

      expect(preview.closing.confirmedAppGross, const Money(25000));
      expect(preview.closing.gross, const Money(25000));
      expect(preview.closing.rideCount, 1);
      expect(preview.legacyIncomeNeedsReview, isFalse);
      expect(preview.canFinalize, isTrue);
    },
  );

  test(
    'adds legacy income only after explicit supplemental classification',
    () {
      final preview = DayClosing.reconcile(
        date: '2027-01-01',
        finalOdometerMeters: 150000,
        now: DateTime(2027, 1, 1, 12),
        rides: [
          _ride(
            id: 'app',
            platform: RidePlatform.uber,
            finishedAt: DateTime(2027, 1, 1, 8),
            fareCents: 25000,
          ),
        ],
        entry: _entry(appGross: 3000, privateIncome: 1500),
        appLegacyIncomeResolution: LegacyIncomeResolution.supplemental,
        privateLegacyIncomeResolution: LegacyIncomeResolution.supplemental,
      );

      expect(preview.closing.confirmedAppGross, const Money(25000));
      expect(preview.closing.manualAdditionalIncome, const Money(4500));
      expect(preview.closing.gross, const Money(29500));
      expect(preview.canFinalize, isTrue);
    },
  );
}
