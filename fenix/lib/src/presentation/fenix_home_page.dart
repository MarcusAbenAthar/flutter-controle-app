import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';
import 'ride_providers.dart';

/// Presentation depends only on the application repository contract.
class FenixHomePage extends ConsumerWidget {
  const FenixHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(rideRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Controle'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Icon(
                Icons.cloud_done,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<SyncedRide>>(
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
          final rides = snapshot.data!;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.directions_car_filled, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    'Núcleo Fênix conectado ao Firebase',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text('${rides.length} corridas carregadas'),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
