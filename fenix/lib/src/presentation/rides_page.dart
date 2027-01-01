import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
import '../domain/ride_metrics.dart';
import '../domain/trip.dart';
import 'formatters.dart';
import 'ride_providers.dart';

class FenixRidesPage extends ConsumerWidget {
  const FenixRidesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(rideRepositoryProvider);
    return StreamBuilder<List<SyncedRide>>(
      stream: repository.watchRides(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Erro ao carregar corridas.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rides = snapshot.data!;
        if (rides.isEmpty) {
          return const Center(child: Text('Nenhuma corrida registrada.'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: rides.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final synced = rides[index];
            final ride = synced.ride;
            final confirmed = ride.contributesToConfirmedGross;
            final fare = confirmed
                ? ride.finalFare
                : ride.offeredFare.isPositive
                ? ride.offeredFare
                : ride.finalFare;
            final fareLabel = confirmed
                ? 'Valor confirmado'
                : ride.status == RideStatus.completed &&
                      ride.finalFare.isPositive
                ? 'Valor em revisão'
                : ride.offeredFare.isPositive
                ? 'Valor da oferta'
                : 'Valor não informado';
            final canShowRates =
                confirmed ||
                (ride.status != RideStatus.completed &&
                    ride.offeredFare.isPositive);
            final tripRate = canShowRates
                ? RideMetrics.farePerKm(
                    fare: fare,
                    distanceMeters: ride.tripDistanceMeters,
                  )
                : null;
            final totalDistance = RideMetrics.getTotalDistanceMeters(
              pickupDistanceMeters: ride.pickupDistanceMeters,
              tripDistanceMeters: ride.tripDistanceMeters,
            );
            final totalRate = canShowRates
                ? RideMetrics.farePerKm(
                    fare: fare,
                    distanceMeters: totalDistance,
                  )
                : null;
            final duration = ride.actualDurationSeconds > 0
                ? ride.actualDurationSeconds
                : ride.estimatedDurationSeconds;
            final createdAt = DateTime.fromMillisecondsSinceEpoch(
              ride.createdAtUtcMs,
              isUtc: true,
            ).toLocal();

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_platformLabel(ride.platform)} • '
                            '${_statusLabel(ride.status)}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '${createdAt.day.toString().padLeft(2, '0')}/'
                          '${createdAt.month.toString().padLeft(2, '0')}/'
                          '${createdAt.year} '
                          '${createdAt.hour.toString().padLeft(2, '0')}:'
                          '${createdAt.minute.toString().padLeft(2, '0')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _localityLabel(
                        ride.pickupLocality,
                        'Origem não informada',
                      ),
                    ),
                    Text(
                      _localityLabel(
                        ride.destinationLocality,
                        'Destino não informado',
                      ),
                    ),
                    const Divider(height: 20),
                    Wrap(
                      spacing: 18,
                      runSpacing: 8,
                      children: [
                        _Metric(
                          label: 'Viagem',
                          value: formatDistance(ride.tripDistanceMeters),
                        ),
                        _Metric(
                          label: 'Até embarque',
                          value: formatDistance(ride.pickupDistanceMeters),
                        ),
                        _Metric(
                          label: 'Total',
                          value: formatDistance(totalDistance),
                        ),
                        _Metric(
                          label: 'Tempo',
                          value: formatDuration(duration),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            fareLabel,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          fare.isPositive ? formatMoney(fare) : '—',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    if (tripRate != null || totalRate != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        children: [
                          if (tripRate != null)
                            _Metric(
                              label: confirmed
                                  ? 'R\$/km viagem'
                                  : 'Oferta/km viagem',
                              value: formatMoney(tripRate),
                            ),
                          if (totalRate != null)
                            _Metric(
                              label: confirmed
                                  ? 'R\$/km total'
                                  : 'Oferta/km total',
                              value: formatMoney(totalRate),
                            ),
                        ],
                      ),
                    ],
                    if (synced.hasPendingWrites)
                      const Text('Aguardando sincronização'),
                    if (synced.isFromCache && !synced.hasPendingWrites)
                      const Text('Dados do cache'),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _platformLabel(RidePlatform platform) => switch (platform) {
    RidePlatform.uber => 'Uber',
    RidePlatform.ninetyNine => '99',
    RidePlatform.private => 'Particular',
  };

  String _statusLabel(RideStatus status) => switch (status) {
    RideStatus.scheduled => 'Agendada',
    RideStatus.awaitingAcceptance => 'Aguardando aceite',
    RideStatus.review => 'Em revisão',
    RideStatus.draft => 'Rascunho',
    RideStatus.completed => 'Concluída',
    RideStatus.cancelled => 'Cancelada',
    RideStatus.discarded => 'Descartada',
  };

  String _localityLabel(Locality? locality, String fallback) {
    if (locality == null) return fallback;
    return '${locality.neighborhood} • '
        '${locality.municipality}/${locality.stateCode}';
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}
