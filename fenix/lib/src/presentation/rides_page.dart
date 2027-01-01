import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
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
            final fare = ride.contributesToConfirmedGross
                ? ride.finalFare
                : ride.offeredFare;
            return Card(
              child: ListTile(
                title: Text(
                  '${_platformLabel(ride.platform)} • ${_statusLabel(ride.status)}',
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                    Text(
                      '${formatDistance(ride.tripDistanceMeters)} • '
                      '${formatDuration(ride.actualDurationSeconds > 0 ? ride.actualDurationSeconds : ride.estimatedDurationSeconds)}',
                    ),
                    if (synced.hasPendingWrites)
                      const Text('Aguardando sincronização'),
                    if (synced.isFromCache && !synced.hasPendingWrites)
                      const Text('Dados do cache'),
                  ],
                ),
                isThreeLine: true,
                trailing: Text(
                  formatMoney(fare),
                  style: Theme.of(context).textTheme.titleMedium,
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
    return '${locality.neighborhood} • ${locality.municipality}/${locality.stateCode}';
  }
}
