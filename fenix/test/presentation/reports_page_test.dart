import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/presentation/reports_page.dart';
import 'package:controle_fenix/src/presentation/ride_providers.dart';

class _FakeRideRepository implements RideRepository {
  _FakeRideRepository(this.rides);

  final List<SyncedRide> rides;

  @override
  Stream<List<SyncedRide>> watchRides() => Stream.value(rides);

  @override
  Stream<SyncedCollection<SyncedRide>> watchRideCollection() => Stream.value(
    SyncedCollection(
      values: rides,
      isFromCache: rides.any((ride) => ride.isFromCache),
      hasPendingWrites: rides.any((ride) => ride.hasPendingWrites),
    ),
  );

  @override
  Future<void> putRide(Ride ride) async {}
}

void main() {
  testWidgets('reports show period selector and confirmed platform totals', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final ride = Ride(
      id: 'report-ride',
      platform: RidePlatform.uber,
      status: RideStatus.completed,
      createdAtUtcMs: now
          .subtract(const Duration(minutes: 20))
          .millisecondsSinceEpoch,
      updatedAtUtcMs: now.millisecondsSinceEpoch,
      finishedAtUtcMs: now.millisecondsSinceEpoch,
      captureId: 'report-capture',
      appearanceId: 'report-appearance',
      cycleId: 'report-cycle',
      finalFare: const Money(2500),
      pickupDistanceMeters: 2000,
      tripDistanceMeters: 8000,
      actualDurationSeconds: 1800,
      valueConfirmed: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rideRepositoryProvider.overrideWithValue(
            _FakeRideRepository([
              SyncedRide(
                ride: ride,
                isFromCache: false,
                hasPendingWrites: false,
              ),
            ]),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: FenixReportsPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('7 dias'), findsOneWidget);
    expect(find.text('30 dias'), findsOneWidget);
    expect(find.text('Tudo'), findsOneWidget);
    expect(find.text('Faturamento confirmado — Uber e 99'), findsOneWidget);
    expect(find.text('R\$ 25,00', skipOffstage: false), findsWidgets);
    expect(find.text('Uber'), findsOneWidget);
    expect(find.text('Distância total com embarque'), findsOneWidget);

    await tester.tap(find.text('Tudo'));
    await tester.pumpAndSettle();

    expect(find.text('Por plataforma'), findsOneWidget);
    expect(
      find.text('Nenhuma corrida confirmada neste período.'),
      findsNothing,
    );
  });
}
