import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/application/day_closing_reconciler.dart';
import 'package:controle_fenix/src/application/financial_repository.dart';
import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

Ride _ride(String id, {int fare = 2500}) => Ride(
  id: id,
  platform: RidePlatform.uber,
  status: RideStatus.completed,
  createdAtUtcMs: DateTime(2027, 1, 1, 8).millisecondsSinceEpoch,
  updatedAtUtcMs: DateTime(2027, 1, 1, 8).millisecondsSinceEpoch,
  finishedAtUtcMs: DateTime(2027, 1, 1, 8).millisecondsSinceEpoch,
  captureId: 'capture-$id',
  finalFare: Money(fare),
  tripDistanceMeters: 10000,
  valueConfirmed: true,
);

void main() {
  test('pending rides and ledger writes are excluded and block finalization', () {
    final result = const DayClosingReconciler().reconcile(
      date: '2027-01-01',
      now: DateTime(2027, 1, 1, 12),
      finalOdometerMeters: 150000,
      rides: [
        SyncedRide(
          ride: _ride('server'),
          isFromCache: false,
          hasPendingWrites: false,
        ),
        SyncedRide(
          ride: _ride('pending', fare: 9000),
          isFromCache: false,
          hasPendingWrites: true,
        ),
      ],
      entry: SyncedValue(
        value: DailyEntry(
          date: '2027-01-01',
          appGross: Money.zero,
          privateAndBonusIncome: Money.zero,
          fuelExpense: Money(5000),
          foodExpense: Money.zero,
          otherExpense: Money.zero,
          odometerDistanceMeters: 0,
          appTripDistanceMeters: 0,
          manualDistance: false,
        ),
        isFromCache: false,
        hasPendingWrites: true,
      ),
    );

    expect(result.preview.closing.confirmedAppGross, const Money(2500));
    expect(result.preview.closing.expenses, Money.zero);
    expect(result.pendingRideCount, 1);
    expect(result.hasPendingEntry, isTrue);
    expect(result.canFinalize, isFalse);
  });

  test('cached server-confirmed records are usable for preview but block finalization', () {
    final result = const DayClosingReconciler().reconcile(
      date: '2027-01-01',
      now: DateTime(2027, 1, 1, 12),
      finalOdometerMeters: 150000,
      rides: [
        SyncedRide(
          ride: _ride('cached'),
          isFromCache: true,
          hasPendingWrites: false,
        ),
      ],
      entry: null,
    );

    expect(result.preview.closing.confirmedAppGross, const Money(2500));
    expect(result.hasCachedData, isTrue);
    expect(result.canFinalize, isFalse);
  });
}
