import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/financial_repository.dart';
import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/finance.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/presentation/fenix_home_page.dart';
import 'package:controle_fenix/src/presentation/financial_providers.dart';
import 'package:controle_fenix/src/presentation/ride_providers.dart';

class _FakeRideRepository implements RideRepository {
  _FakeRideRepository(this.rides);

  final List<Ride> rides;

  @override
  Stream<List<SyncedRide>> watchRides() => Stream.value([
    for (final ride in rides)
      SyncedRide(ride: ride, isFromCache: false, hasPendingWrites: false),
  ]);

  @override
  Stream<SyncedCollection<SyncedRide>> watchRideCollection() =>
      Stream.value(
        SyncedCollection(
          values: [
            for (final ride in rides)
              SyncedRide(
                ride: ride,
                isFromCache: false,
                hasPendingWrites: false,
              ),
          ],
          isFromCache: false,
          hasPendingWrites: false,
        ),
      );

  @override
  Future<void> putRide(Ride ride) async {}
}

class _FakeFinancialRepository implements FinancialRepository {
  @override
  Stream<List<SyncedValue<DailyEntry>>> watchEntries() => Stream.value([]);

  @override
  Stream<SyncedCollection<SyncedValue<DailyEntry>>> watchEntryCollection() =>
      Stream.value(
        const SyncedCollection(
          values: [],
          isFromCache: false,
          hasPendingWrites: false,
        ),
      );

  @override
  Future<void> putEntry(DailyEntry entry) async {}

  @override
  Future<void> deleteEntry(String date) async {}

  @override
  Stream<List<SyncedValue<DayClosing>>> watchClosings() => Stream.value([]);

  @override
  Future<void> putClosing(DayClosing closing) async {}

  @override
  Future<void> deleteClosing(String date) async {}

  @override
  Stream<SyncedValue<DriverSettings>?> watchSettings() => Stream.value(null);

  @override
  Future<void> putSettings(DriverSettings settings) async {}
}

void main() {
  testWidgets(
    'home keeps app gross and private income separate',
    (tester) async {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));
      final rides = [
        Ride(
          id: 'uber-finished-today',
          platform: RidePlatform.uber,
          status: RideStatus.completed,
          createdAtUtcMs: yesterday.millisecondsSinceEpoch,
          updatedAtUtcMs: now.millisecondsSinceEpoch,
          finishedAtUtcMs: now
              .subtract(const Duration(minutes: 2))
              .millisecondsSinceEpoch,
          captureId: 'capture-uber',
          finalFare: const Money(2500),
          tripDistanceMeters: 5000,
          actualDurationSeconds: 600,
          valueConfirmed: true,
        ),
        Ride(
          id: 'private-finished-today',
          platform: RidePlatform.private,
          status: RideStatus.completed,
          createdAtUtcMs: now.millisecondsSinceEpoch,
          updatedAtUtcMs: now.millisecondsSinceEpoch,
          finishedAtUtcMs: now
              .subtract(const Duration(minutes: 1))
              .millisecondsSinceEpoch,
          captureId: 'manual-private',
          finalFare: const Money(9000),
          tripDistanceMeters: 10000,
          actualDurationSeconds: 1200,
          valueConfirmed: true,
        ),
        Ride(
          id: 'future-completion',
          platform: RidePlatform.uber,
          status: RideStatus.completed,
          createdAtUtcMs: now.millisecondsSinceEpoch,
          updatedAtUtcMs: now.millisecondsSinceEpoch,
          finishedAtUtcMs: now
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch,
          captureId: 'capture-future',
          finalFare: const Money(5000),
          tripDistanceMeters: 5000,
          valueConfirmed: true,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            rideRepositoryProvider.overrideWithValue(
              _FakeRideRepository(rides),
            ),
            financialRepositoryProvider.overrideWithValue(
              _FakeFinancialRepository(),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: FenixHomePage())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Corridas de app confirmadas'), findsOneWidget);
      expect(find.text('Faturamento confirmado — Uber e 99'), findsOneWidget);
      expect(find.text('R\$ 25,00'), findsOneWidget);
      expect(find.text('Corridas particulares confirmadas'), findsOneWidget);
      expect(find.text('R\$ 90,00'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Fechamento diário'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Fechamento diário'), findsOneWidget);
    },
  );
}
