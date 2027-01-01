import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/financial_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/finance.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/presentation/budget_page.dart';
import 'package:controle_fenix/src/presentation/financial_providers.dart';

class _FakeFinancialRepository implements FinancialRepository {
  _FakeFinancialRepository(this.settings);

  final DriverSettings? settings;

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
  Stream<SyncedValue<DriverSettings>?> watchSettings() => Stream.value(
    settings == null
        ? null
        : SyncedValue(
            value: settings!,
            isFromCache: false,
            hasPendingWrites: false,
          ),
  );

  @override
  Future<void> putSettings(DriverSettings settings) async {}
}

const _settings = DriverSettings(
  vehicleCostPerWeek: Money(93500),
  distanceBudgetPerWeekMeters: 1500000,
  fuelPricePerLitre: Money(370),
  valuePerMinute: Money(50),
  consumptionMilliKmPerLitre: 10000,
  dailyNetTarget: Money(30000),
  vehiclePaymentWeekday: DateTime.monday,
);

void main() {
  testWidgets('budget page requires driver settings before calculating', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financialRepositoryProvider.overrideWithValue(
            _FakeFinancialRepository(null),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: FenixBudgetPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Configure os custos do veículo na aba Conta'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('calculate-budget')), findsNothing);
  });

  testWidgets('calculates a private quote with a visible cost breakdown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financialRepositoryProvider.overrideWithValue(
            _FakeFinancialRepository(_settings),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: FenixBudgetPage())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('budget-distance')), '10');
    await tester.enterText(find.byKey(const ValueKey('budget-duration')), '60');
    await tester.enterText(
      find.byKey(const ValueKey('budget-outbound-tolls')),
      '12,00',
    );
    await tester.enterText(
      find.byKey(const ValueKey('budget-return-tolls')),
      '8,00',
    );
    await tester.enterText(
      find.byKey(const ValueKey('budget-additional')),
      '5,00',
    );
    await tester.tap(find.text('Incluir pedágios da volta'));
    await tester.tap(find.byKey(const ValueKey('calculate-budget')));
    await tester.pumpAndSettle();

    expect(find.text('Composição do orçamento'), findsOneWidget);
    expect(find.text('Custo do veículo e combustível'), findsOneWidget);
    expect(find.text('Custo do tempo'), findsOneWidget);
    expect(find.text('Pedágios de ida'), findsOneWidget);
    expect(find.text('Pedágios de volta'), findsOneWidget);
    expect(find.text('Preço calculado'), findsOneWidget);
    expect(find.text('R\$ 64,93'), findsOneWidget);
    expect(find.text('R\$ 6,49'), findsOneWidget);
  });

  testWidgets('return tolls are excluded unless explicitly selected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financialRepositoryProvider.overrideWithValue(
            _FakeFinancialRepository(_settings),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: FenixBudgetPage())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('budget-distance')), '10');
    await tester.enterText(find.byKey(const ValueKey('budget-duration')), '60');
    await tester.enterText(
      find.byKey(const ValueKey('budget-outbound-tolls')),
      '12,00',
    );
    await tester.enterText(
      find.byKey(const ValueKey('budget-return-tolls')),
      '8,00',
    );
    await tester.tap(find.byKey(const ValueKey('calculate-budget')));
    await tester.pumpAndSettle();

    expect(find.text('R\$ 51,93'), findsOneWidget);
  });
}
