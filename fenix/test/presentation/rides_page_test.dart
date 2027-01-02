import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/application/sync_metadata.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/presentation/ride_providers.dart';
import 'package:controle_fenix/src/presentation/rides_page.dart';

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
  testWidgets('ride card shows locality, time, distances and both rates', (
    tester,
  ) async {
    final ride = Ride(
      id: 'ride-1',
      platform: RidePlatform.uber,
      status: RideStatus.completed,
      createdAtUtcMs: DateTime.utc(2027, 1, 1, 13).millisecondsSinceEpoch,
      updatedAtUtcMs: DateTime.utc(2027, 1, 1, 13).millisecondsSinceEpoch,
      captureId: 'capture-1',
      offeredFare: const Money(2500),
      finalFare: const Money(2500),
      pickupDistanceMeters: 5000,
      tripDistanceMeters: 10000,
      actualDurationSeconds: 1800,
      pickupLocality: const Locality(
        neighborhood: 'Centro',
        municipality: 'Campinas',
        stateCode: 'SP',
      ),
      destinationLocality: const Locality(
        neighborhood: 'Taquaral',
        municipality: 'Campinas',
        stateCode: 'SP',
      ),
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
        child: const MaterialApp(home: Scaffold(body: FenixRidesPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Adicionar corrida manual'), findsOneWidget);
    expect(find.textContaining('Centro • Campinas/SP'), findsOneWidget);
    expect(find.textContaining('Taquaral • Campinas/SP'), findsOneWidget);
    expect(find.text('R\$/km viagem'), findsOneWidget);
    expect(find.text('R\$/km total'), findsOneWidget);
    expect(find.text('R\$ 2,50'), findsWidgets);
    expect(find.text('R\$ 1,67'), findsOneWidget);
    expect(find.text('Até embarque'), findsOneWidget);
    expect(find.text('Tempo'), findsOneWidget);
  });

  testWidgets('unconfirmed completed ride does not show confirmed rates', (
    tester,
  ) async {
    final ride = Ride(
      id: 'ride-2',
      platform: RidePlatform.ninetyNine,
      status: RideStatus.completed,
      createdAtUtcMs: 1000,
      updatedAtUtcMs: 1000,
      captureId: 'capture-2',
      offeredFare: const Money(3000),
      finalFare: const Money(2800),
      tripDistanceMeters: 10000,
      valueConfirmed: false,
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
        child: const MaterialApp(home: Scaffold(body: FenixRidesPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Valor em revisão'), findsOneWidget);
    expect(find.text('R\$/km viagem'), findsNothing);
    expect(find.text('Oferta/km viagem'), findsNothing);
  });
}
