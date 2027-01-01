import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/trip.dart';
import 'firebase_session.dart';
import 'ride_firestore_codec.dart';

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

class FirestoreRideRepository {
  FirestoreRideRepository(
    this._session, {
    RideFirestoreCodec codec = const RideFirestoreCodec(),
  }) : _codec = codec;

  final FirebaseSession _session;
  final RideFirestoreCodec _codec;

  CollectionReference<Map<String, dynamic>> get _rides {
    _session.requireCurrent();
    return _session.firestore
        .collection('usuarios')
        .doc(_session.uid)
        .collection('corridas');
  }

  Stream<List<SyncedRide>> watchRides() {
    return _rides
        .orderBy('createdAtUtcMs', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          return snapshot.docs
              .map((document) {
                return SyncedRide(
                  ride: _codec.decode(document.id, document.data()),
                  isFromCache: snapshot.metadata.isFromCache,
                  hasPendingWrites: document.metadata.hasPendingWrites,
                );
              })
              .toList(growable: false);
        });
  }

  /// The domain ID is assigned once and reused on every retry.
  /// Firestore mobile SDK persists pending writes while offline.
  Future<void> putRide(Ride ride) async {
    _session.requireCurrent();
    final payload = _codec.encode(ride);
    await _rides.doc(ride.id).set(payload, SetOptions(merge: false));
  }
}
