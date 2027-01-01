import '../domain/trip.dart';

/// Read/write boundary consumed by application and presentation code.
abstract interface class RideRepository {
  Stream<List<SyncedRide>> watchRides();

  Future<void> putRide(Ride ride);
}

/// Synchronization metadata is explicit so pending writes are not presented
/// as server-confirmed data.
class SyncedRide {
  const SyncedRide({
    required this.ride,
    required this.isFromCache,
    required this.hasPendingWrites,
  });

  final Ride ride;
  final bool isFromCache;
  final bool hasPendingWrites;
}
