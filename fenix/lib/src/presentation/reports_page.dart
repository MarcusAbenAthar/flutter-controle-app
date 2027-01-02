import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
import '../domain/ride_reports.dart';
import '../domain/trip.dart';
import 'formatters.dart';
import 'ride_providers.dart';

class FenixReportsPage extends ConsumerStatefulWidget {
  const FenixReportsPage({super.key});

  @override
  ConsumerState<FenixReportsPage> createState() => _FenixReportsPageState();
}

class _FenixReportsPageState extends ConsumerState<FenixReportsPage> {
  RideReportPeriod _period = RideReportPeriod.today;

  @override
  Widget build(BuildContext context) {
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

        final summary = RideReportSummary.calculate(
          rides: snapshot.data!.map((item) => item.ride),
          now: DateTime.now(),
          period: _period,
        );
        final overall = summary.overall;

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Relatórios',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            SegmentedButton<RideReportPeriod>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: RideReportPeriod.today,
                  label: Text('Hoje'),
                ),
                ButtonSegment(
                  value: RideReportPeriod.lastSevenDays,
                  label: Text('7 dias'),
                ),
                ButtonSegment(
                  value: RideReportPeriod.lastThirtyDays,
                  label: Text('30 dias'),
                ),
                ButtonSegment(
                  value: RideReportPeriod.allTime,
                  label: Text('Tudo'),
                ),
              ],
              selected: {_period},
              onSelectionChanged: (selection) {
                setState(() => _period = selection.first);
              },
            ),
            const SizedBox(height: 16),
            _MetricCard(
              label: 'Corridas confirmadas',
              value: '${overall.rideCount}',
            ),
            _MetricCard(
              label: 'Faturamento confirmado — Uber e 99',
              value: formatMoney(overall.gross),
            ),
            _MetricCard(
              label: 'Receita particular (separada)',
              value: formatMoney(summary.privateRides.gross),
            ),
            _MetricCard(
              label: 'Corridas particulares',
              value: '${summary.privateRides.rideCount}',
            ),
            _MetricCard(
              label: 'Distância das viagens',
              value: formatDistance(overall.tripDistanceMeters),
            ),
            _MetricCard(
              label: 'Distância total com embarque',
              value: formatDistance(overall.totalDistanceMeters),
            ),
            _MetricCard(
              label: 'Tempo de viagem',
              value: formatDuration(overall.durationSeconds),
            ),
            _MetricCard(
              label: 'Faturamento por km de viagem',
              value: overall.revenuePerTripKm == null
                  ? '—'
                  : formatMoney(overall.revenuePerTripKm!),
            ),
            _MetricCard(
              label: 'Faturamento por km total',
              value: overall.revenuePerTotalKm == null
                  ? '—'
                  : formatMoney(overall.revenuePerTotalKm!),
            ),
            const SizedBox(height: 16),
            Text(
              'Por plataforma',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (summary.byPlatform.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Nenhuma corrida confirmada neste período.'),
              ),
            for (final entry in summary.byPlatform.entries)
              _PlatformCard(platform: entry.key, totals: entry.value),
            if (snapshot.data!.any((item) => item.hasPendingWrites))
              const Text('Existem alterações aguardando sincronização.'),
            if (snapshot.data!.any((item) => item.isFromCache))
              const Text('Parte dos dados foi carregada do cache.'),
            const SizedBox(height: 8),
            const Text(
              'Somente corridas concluídas, com valor confirmado, distância '
              'positiva e sem revisão pendente entram nos totais.',
            ),
          ],
        );
      },
    );
  }
}

class _PlatformCard extends StatelessWidget {
  const _PlatformCard({required this.platform, required this.totals});

  final RidePlatform platform;
  final RideReportTotals totals;

  @override
  Widget build(BuildContext context) {
    final label = switch (platform) {
      RidePlatform.uber => 'Uber',
      RidePlatform.ninetyNine => '99',
      RidePlatform.private => 'Particular',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _MetricLine(label: 'Corridas', value: '${totals.rideCount}'),
            _MetricLine(label: 'Faturamento', value: formatMoney(totals.gross)),
            _MetricLine(
              label: 'Distância total',
              value: formatDistance(totals.totalDistanceMeters),
            ),
          ],
        ),
      ),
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

class _MetricLine extends StatelessWidget {
  const _MetricLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value),
        ],
      ),
    );
  }
}
