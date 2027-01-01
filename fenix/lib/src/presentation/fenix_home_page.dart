import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
import '../domain/ride_reports.dart';
import '../domain/trip.dart';
import 'formatters.dart';
import 'ride_providers.dart';

/// Today's overview reuses the domain report rules rather than duplicating
/// financial aggregation inside the presentation layer.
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
        final rides = snapshot.data!.map((item) => item.ride).toList();
        final registeredToday = rides.where((ride) {
          final createdAt = DateTime.fromMillisecondsSinceEpoch(
            ride.createdAtUtcMs,
            isUtc: true,
          ).toLocal();
          return !createdAt.isBefore(startOfDay) &&
              createdAt.isBefore(endOfDay);
        }).length;
        final summary = RideReportSummary.calculate(
          rides: rides,
          now: now,
          period: RideReportPeriod.today,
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
              label: 'Corridas registradas hoje',
              value: '$registeredToday',
            ),
            _TodayMetric(
              label: 'Corridas de app confirmadas',
              value: '${summary.overall.rideCount}',
            ),
            _TodayMetric(
              label: 'Faturamento confirmado — Uber e 99',
              value: formatMoney(summary.overall.gross),
            ),
            _TodayMetric(
              label: 'Distância das viagens de app',
              value: formatDistance(summary.overall.tripDistanceMeters),
            ),
            _TodayMetric(
              label: 'Corridas particulares confirmadas',
              value: '${summary.privateRides.rideCount}',
            ),
            _TodayMetric(
              label: 'Receita particular (separada)',
              value: formatMoney(summary.privateRides.gross),
            ),
            if (snapshot.data!.any((item) => item.hasPendingWrites))
              const Text('Existem alterações aguardando sincronização.'),
            if (snapshot.data!.any((item) => item.isFromCache))
              const Text('Parte dos dados foi carregada do cache.'),
            const SizedBox(height: 12),
            const Text(
              'O faturamento de Uber e 99 não inclui corridas particulares. '
              'Somente corridas concluídas, confirmadas e com distância '
              'positiva entram nos totais.',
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
        trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}
