import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/financial_repository.dart';
import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/finance.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/presentation/financial_providers.dart';
import 'package:controle_fenix/src/presentation/fenix_shell.dart';
import 'package:controle_fenix/src/presentation/ride_providers.dart';

class _FakeRideRepository implements RideRepository {
  @override
  Stream<List<SyncedRide>> watchRides() => Stream.value(const []);

  @override
  Stream<SyncedCollection<SyncedRide>> watchRideCollection() => Stream.value(
    const SyncedCollection(
      values: [],
      isFromCache: false,
      hasPendingWrites: false,
    ),
  );

  @override
  Future<void> putRide(Ride ride) async {}
}

class _FakeFinancialRepository implements FinancialRepository {
  @override
  Stream<List<SyncedValue<DailyEntry>>> watchEntries() =>
      Stream.value(const []);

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
  Stream<List<SyncedValue<DayClosing>>> watchClosings() =>
      Stream.value(const []);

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
  testWidgets('shell exposes the five legacy navigation destinations', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rideRepositoryProvider.overrideWithValue(_FakeRideRepository()),
          financialRepositoryProvider.overrideWithValue(
            _FakeFinancialRepository(),
          ),
        ],
        child: const MaterialApp(home: FenixShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hoje'), findsWidgets);
    expect(find.text('Corridas'), findsWidgets);
    expect(find.text('Orçamento'), findsWidgets);
    expect(find.text('Relatórios'), findsWidgets);
    expect(find.text('Conta'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('tab-account')));
    await tester.pumpAndSettle();

    expect(find.text('Custos do motorista'), findsOneWidget);
  });
}
