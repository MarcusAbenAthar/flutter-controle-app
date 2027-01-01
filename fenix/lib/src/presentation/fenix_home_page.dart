import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
import '../domain/money.dart';
import '../domain/trip.dart';
import 'formatters.dart';
import 'ride_providers.dart';

/// Today's confirmed overview. The application port owns data access;
/// the domain object decides which rides contribute to confirmed gross.
class FenixHomePage extends ConsumerWidget {
  const FenixHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(rideRepositoryProvider);
    return StreamBuilder<List<SyncedRide>>(
      stream: repository.watchRides(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Erro ao carregar corridas do Firestore.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final now = DateTime.now();
        final startOfDay = DateTime(now.year, now.month, now.day);
        final endOfDay = startOfDay.add(const Duration(days: 1));
        final todayRides = snapshot.data!
            .map((item) => item.ride)
            .where((ride) {
              final created = DateTime.fromMillisecondsSinceEpoch(
                ride.createdAtUtcMs,
                isUtc: true,
              ).toLocal();
              return !created.isBefore(startOfDay) && created.isBefore(endOfDay);
            })
            .toList(growable: false);
        final confirmedToday = todayRides
            .where((ride) => ride.contributesToConfirmedGross)
            .toList(growable: false);
        final grossCents = confirmedToday.fold<int>(
          0,
          (total, ride) => total + ride.finalFare.cents,
        );
        final distanceMeters = confirmedToday.fold<int>(
          0,
          (total, ride) => total + ride.tripDistanceMeters,
        );

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Resumo de hoje',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            _TodayMetric(
              label: 'Corridas registradas',
              value: '${todayRides.length}',
            ),
            _TodayMetric(
              label: 'Corridas com faturamento confirmado',
              value: '${confirmedToday.length}',
            ),
            _TodayMetric(
              label: 'Faturamento confirmado',
              value: formatMoney(Money(grossCents)),
            ),
            _TodayMetric(
              label: 'Distância das corridas confirmadas',
              value: formatDistance(distanceMeters),
            ),
            const SizedBox(height: 12),
            const Text(
              'Corridas em revisão, sem valor confirmado ou sem distância '
              'positiva não entram no faturamento.',
            ),
          ],
        );
      },
    );
  }
}

class _TodayMetric extends StatelessWidget {
  const _TodayMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(label),
        trailing: Text(
          value,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
