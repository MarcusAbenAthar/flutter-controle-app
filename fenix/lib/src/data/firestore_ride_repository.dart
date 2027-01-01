import 'package:cloud_firestore/cloud_firestore.dart';

import '../application/ride_repository.dart';
import '../application/sync_metadata.dart';
import '../domain/trip.dart';
import 'firebase_session.dart';
import 'ride_firestore_codec.dart';

class FirestoreRideRepository implements RideRepository {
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

  @override
  Stream<List<SyncedRide>> watchRides() =>
      watchRideCollection().map((snapshot) => snapshot.values);

  @override
  Stream<SyncedCollection<SyncedRide>> watchRideCollection() =>
      _rides
          .orderBy('createdAtUtcMs', descending: true)
          .snapshots(includeMetadataChanges: true)
          .map((snapshot) {
            final values = snapshot.docs
                .map(
                  (document) => SyncedRide(
                    ride: _codec.decode(document.id, document.data()),
                    isFromCache: snapshot.metadata.isFromCache,
                    hasPendingWrites: document.metadata.hasPendingWrites,
                  ),
                )
                .toList(growable: false);
            return SyncedCollection(
              values: values,
              isFromCache: snapshot.metadata.isFromCache,
              hasPendingWrites: snapshot.metadata.hasPendingWrites,
            );
          });

  /// The domain ID is assigned once and reused on every retry.
  /// Firestore mobile SDK persists pending writes while offline.
  @override
  Future<void> putRide(Ride ride) async {
    _session.requireCurrent();
    final payload = _codec.encode(ride);
    await _rides.doc(ride.id).set(payload, SetOptions(merge: false));
  }
}
