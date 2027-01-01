import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
import '../domain/money.dart';
import 'formatters.dart';
import 'ride_providers.dart';

class FenixReportsPage extends ConsumerWidget {
  const FenixReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(rideRepositoryProvider);
    return StreamBuilder<List<SyncedRide>>(
      stream: repository.watchRides(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Erro ao carregar relatórios.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final confirmed = snapshot.data!
            .map((item) => item.ride)
            .where((ride) => ride.contributesToConfirmedGross)
            .toList(growable: false);
        final grossCents = confirmed.fold<int>(
          0,
          (total, ride) => total + ride.finalFare.cents,
        );
        final distanceMeters = confirmed.fold<int>(
          0,
          (total, ride) => total + ride.tripDistanceMeters,
        );
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Resumo consolidado',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            _MetricCard(
              label: 'Corridas confirmadas',
              value: '${confirmed.length}',
            ),
            _MetricCard(
              label: 'Faturamento confirmado',
              value: formatMoney(Money(grossCents)),
            ),
            _MetricCard(
              label: 'Distância das corridas',
              value: formatDistance(distanceMeters),
            ),
            const SizedBox(height: 12),
            const Text(
              'Os valores incluem somente corridas concluídas, com valor '
              'confirmado, quilometragem positiva e sem revisão pendente.',
            ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(label),
        trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}
