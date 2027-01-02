import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/day_closing_finalizer.dart';
import 'package:controle_fenix/src/application/day_closing_reconciler.dart';
import 'package:controle_fenix/src/application/financial_repository.dart';
import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

class _FakeFinancialRepository implements FinancialRepository {
  DayClosing? saved;

  @override
  Future<void> putClosing(DayClosing closing) async {
    if (saved != null) {
      if (saved!.date != closing.date ||
          saved!.confirmedAppGross != closing.confirmedAppGross ||
          saved!.confirmedPrivateGross != closing.confirmedPrivateGross ||
          saved!.manualAdditionalIncome != closing.manualAdditionalIncome ||
          saved!.expenses != closing.expenses ||
          saved!.finalOdometerMeters != closing.finalOdometerMeters) {
        throw StateError('Already finalized with different values');
      }
      return;
    }
    saved = closing;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Ride _ride() => Ride(
  id: 'ride-1',
  platform: RidePlatform.uber,
  status: RideStatus.completed,
  createdAtUtcMs: DateTime(2027, 1, 1, 8).millisecondsSinceEpoch,
  updatedAtUtcMs: DateTime(2027, 1, 1, 8).millisecondsSinceEpoch,
  finishedAtUtcMs: DateTime(2027, 1, 1, 8).millisecondsSinceEpoch,
  captureId: 'capture-1',
  finalFare: Money(2500),
  tripDistanceMeters: 10000,
  valueConfirmed: true,
);

void main() {
  test('finalizes a reconciled server-backed day exactly once', () async {
    final repository = _FakeFinancialRepository();
    final reconciled = const DayClosingReconciler().reconcile(
      date: '2027-01-01',
      now: DateTime(2027, 1, 1, 12),
      initialOdometerMeters: 140000,
      finalOdometerMeters: 150000,
      rides: SyncedCollection(
        isFromCache: false,
        hasPendingWrites: false,
        values: [
          SyncedRide(
            ride: _ride(),
            isFromCache: false,
            hasPendingWrites: false,
          ),
        ],
      ),
      entries: const SyncedCollection(
        values: [],
        isFromCache: false,
        hasPendingWrites: false,
      ),
    );
    final finalizer = DayClosingFinalizer(repository);

    await finalizer.finalize(reconciled);

    expect(repository.saved?.confirmedAppGross, const Money(2500));
    await expectLater(finalizer.finalize(reconciled), completes);
  });

  test('refuses to persist a preview with unresolved legacy income', () async {
    final repository = _FakeFinancialRepository();
    final entry = DailyEntry(
      date: '2027-01-01',
      appGross: Money(2500),
      privateAndBonusIncome: Money.zero,
      fuelExpense: Money.zero,
      foodExpense: Money.zero,
      otherExpense: Money.zero,
      odometerDistanceMeters: 0,
      appTripDistanceMeters: 0,
      manualDistance: false,
    );
    final reconciled = const DayClosingReconciler().reconcile(
      date: '2027-01-01',
      now: DateTime(2027, 1, 1, 12),
      finalOdometerMeters: 150000,
      rides: const SyncedCollection(
        values: [],
        isFromCache: false,
        hasPendingWrites: false,
      ),
      entries: SyncedCollection(
        isFromCache: false,
        hasPendingWrites: false,
        values: [
          SyncedValue(
            value: entry,
            isFromCache: false,
            hasPendingWrites: false,
          ),
        ],
      ),
    );

    await expectLater(
      DayClosingFinalizer(repository).finalize(reconciled),
      throwsStateError,
    );
    expect(repository.saved, isNull);
  });
}
