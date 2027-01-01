import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/financial_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/daily_entry.dart';
import 'package:controle_fenix/src/domain/day_closing.dart';
import 'package:controle_fenix/src/domain/finance.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/presentation/account_page.dart';
import 'package:controle_fenix/src/presentation/financial_providers.dart';

class _FakeFinancialRepository implements FinancialRepository {
  DriverSettings? saved;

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
    saved == null
        ? null
        : SyncedValue(
            value: saved!,
            isFromCache: false,
            hasPendingWrites: false,
          ),
  );

  @override
  Future<void> putSettings(DriverSettings settings) async {
    saved = settings;
  }
}

void main() {
  testWidgets('account settings are parsed and saved as integer units', (
    tester,
  ) async {
    final repository = _FakeFinancialRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [financialRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: FenixAccountPage())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('settings-weekly-vehicle-cost')),
      'R\$ 935,00',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings-weekly-distance')),
      '1.500',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings-fuel-price')),
      'R\$ 3,70',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings-consumption')),
      '10,0',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings-value-per-minute')),
      'R\$ 0,50',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings-daily-target')),
      'R\$ 300,00',
    );
    final saveButton = find.byKey(const ValueKey('settings-save'));
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(repository.saved, isNotNull);
    expect(repository.saved!.vehicleCostPerWeek, Money(93500));
    expect(repository.saved!.distanceBudgetPerWeekMeters, 1500000);
    expect(repository.saved!.fuelPricePerLitre, Money(370));
    expect(repository.saved!.consumptionMilliKmPerLitre, 10000);
    expect(repository.saved!.valuePerMinute, Money(50));
    expect(repository.saved!.dailyNetTarget, Money(30000));
  });
}
