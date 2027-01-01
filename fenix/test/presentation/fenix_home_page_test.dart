import 'package:material_ui/material_ui.dart';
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
  Stream<SyncedCollection<SyncedRide>> watchRideCollection() => Stream.value(
    SyncedCollection(
      values: [
        for (final ride in rides)
          SyncedRide(ride: ride, isFromCache: false, hasPendingWrites: false),
      ],
      isFromCache: false,
      hasPendingWrites: false,
    ),
  );

  @override
  Future<void> putRide(Ride ride) async {}
}

class _FakeFinancialRepository implements FinancialRepository {
  _FakeFinancialRepository({
    this.closings = const [],
    this.entries = const [],
  });

  final List<DayClosing> closings;
  final List<DailyEntry> entries;

  @override
  Stream<List<SyncedValue<DailyEntry>>> watchEntries() => Stream.value([
    for (final entry in entries)
      SyncedValue(value: entry, isFromCache: false, hasPendingWrites: false),
  ]);

  @override
  Stream<SyncedCollection<SyncedValue<DailyEntry>>> watchEntryCollection() =>
      Stream.value(
        SyncedCollection(
          values: [
            for (final entry in entries)
              SyncedValue(
                value: entry,
                isFromCache: false,
                hasPendingWrites: false,
              ),
          ],
          isFromCache: false,
          hasPendingWrites: false,
        ),
      );

  @override
  Future<void> putEntry(DailyEntry entry) async {}

  @override
  Future<void> deleteEntry(String date) async {}

  @override
  Stream<List<SyncedValue<DayClosing>>> watchClosings() => Stream.value([
    for (final closing in closings)
      SyncedValue(value: closing, isFromCache: false, hasPendingWrites: false),
  ]);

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
  testWidgets('home keeps app gross and private income separate', (
    tester,
  ) async {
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
          rideRepositoryProvider.overrideWithValue(_FakeRideRepository(rides)),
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
  });

  testWidgets('finalized day displays the immutable saved snapshot', (
    tester,
  ) async {
    final now = DateTime.now();
    final date = now.toIso8601String().substring(0, 10);
    final saved = DayClosing(
      date: date,
      initialOdometerMeters: 0,
      finalOdometerMeters: 152345,
      confirmedAppGross: const Money(12345),
      confirmedPrivateGross: const Money(5000),
      manualAdditionalIncome: Money.zero,
      expenses: const Money(2345),
      rideCount: 7,
      totalRideDistanceMeters: 45000,
      appTripDistanceMeters: 30000,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rideRepositoryProvider.overrideWithValue(
            _FakeRideRepository(const []),
          ),
          financialRepositoryProvider.overrideWithValue(
            _FakeFinancialRepository(
              closings: [saved],
              entries: [
                DailyEntry(
                  date: date,
                  appGross: const Money(12345),
                  privateAndBonusIncome: const Money(5000),
                  fuelExpense: Money.zero,
                  foodExpense: Money.zero,
                  otherExpense: Money.zero,
                  odometerDistanceMeters: 0,
                  appTripDistanceMeters: 0,
                  manualDistance: false,
                ),
              ],
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: FenixHomePage())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Fechamento diário'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('R\$ 123,45'), findsOneWidget);
    expect(find.text('R\$ 50,00'), findsOneWidget);
    expect(find.text('R\$ 23,45'), findsOneWidget);
    expect(find.text('R\$ 150,00'), findsOneWidget);
    expect(find.text('Reabrir fechamento'), findsOneWidget);
    final finalizeButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Finalizar dia'),
    );
    expect(finalizeButton.onPressed, isNull);
    expect(find.text('152,345'), findsOneWidget);
    expect(find.text('Não registrado'), findsOneWidget);
    expect(find.text('Valor manual antigo de aplicativos:'), findsNothing);
    expect(
      find.text('Valor manual antigo particular/bonificação:'),
      findsNothing,
    );
    expect(
      find.text('Classifique os valores manuais antigos para continuar.'),
      findsNothing,
    );
  });
}
