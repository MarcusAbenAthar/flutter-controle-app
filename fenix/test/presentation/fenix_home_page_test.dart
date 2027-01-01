import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/application/ride_repository.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/presentation/fenix_home_page.dart';
import 'package:controle_fenix/src/presentation/ride_providers.dart';

class _FakeRideRepository implements RideRepository {
  @override
  Stream<List<SyncedRide>> watchRides() => Stream.value(const []);

  @override
  Future<void> putRide(Ride ride) async {}
}

void main() {
  testWidgets('home page consumes the application repository contract', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rideRepositoryProvider.overrideWithValue(_FakeRideRepository()),
        ],
        child: const MaterialApp(home: Scaffold(body: FenixHomePage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0'), findsWidgets);
    expect(find.text('Resumo de hoje'), findsOneWidget);
  });
}
