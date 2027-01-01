import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/money.dart';
import '../domain/trip.dart';
import 'firebase_session.dart';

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
  FirestoreRideRepository(this._session);

  final FirebaseSession _session;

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
          return snapshot.docs.map((document) {
            return SyncedRide(
              ride: _decode(document.id, document.data()),
              isFromCache: snapshot.metadata.isFromCache,
              hasPendingWrites: document.metadata.hasPendingWrites,
            );
          }).toList(growable: false);
        });
  }

  /// The domain ID is assigned once and reused on every retry.
  /// Firestore mobile SDK persists pending writes while offline.
  Future<void> putRide(Ride ride) async {
    if (ride.id.trim().isEmpty) {
      throw ArgumentError.value(ride.id, 'ride.id', 'ID cannot be empty');
    }
    if (ride.isAutomatic && ride.captureId.trim().isEmpty) {
      throw ArgumentError('Automatic rides require a capture identity.');
    }
    _session.requireCurrent();
    await _rides.doc(ride.id).set(_encode(ride), SetOptions(merge: false));
  }

  Map<String, dynamic> _encode(Ride ride) {
    return {
      'schemaVersion': 1,
      'id': ride.id,
      'platform': ride.platform.name,
      'status': ride.status.name,
      'createdAtUtcMs': ride.createdAtUtcMs,
      'updatedAtUtcMs': ride.updatedAtUtcMs,
      'captureId': ride.captureId,
      'isAutomatic': ride.isAutomatic,
      'category': ride.category,
      'offeredFareCents': ride.offeredFare.cents,
      'finalFareCents': ride.finalFare.cents,
      'pickupDistanceMeters': ride.pickupDistanceMeters,
      'tripDistanceMeters': ride.tripDistanceMeters,
      'estimatedDurationSeconds': ride.estimatedDurationSeconds,
      'actualDurationSeconds': ride.actualDurationSeconds,
      'startedAtUtcMs': ride.startedAtUtcMs,
      'finishedAtUtcMs': ride.finishedAtUtcMs,
      'pickupLocality': _encodeLocality(ride.pickupLocality),
      'destinationLocality': _encodeLocality(ride.destinationLocality),
      'valueReadFromScreen': ride.valueReadFromScreen,
      'adjustmentNeedsReview': ride.adjustmentNeedsReview,
      'valueConfirmed': ride.valueConfirmed,
      'evidenceCode': ride.evidenceCode,
    };
  }

  Ride _decode(String documentId, Map<String, dynamic> data) {
    if (data['schemaVersion'] != 1 || data['id'] != documentId) {
      throw FormatException('Unsupported or inconsistent ride document.');
    }

    return Ride(
      id: documentId,
      platform: RidePlatform.values.byName(data['platform'] as String),
      status: RideStatus.values.byName(data['status'] as String),
      createdAtUtcMs: data['createdAtUtcMs'] as int,
      updatedAtUtcMs: data['updatedAtUtcMs'] as int,
      captureId: data['captureId'] as String? ?? '',
      isAutomatic: data['isAutomatic'] as bool? ?? false,
      category: data['category'] as String?,
      offeredFare: Money(data['offeredFareCents'] as int? ?? 0),
      finalFare: Money(data['finalFareCents'] as int? ?? 0),
      pickupDistanceMeters: data['pickupDistanceMeters'] as int? ?? 0,
      tripDistanceMeters: data['tripDistanceMeters'] as int? ?? 0,
      estimatedDurationSeconds: data['estimatedDurationSeconds'] as int? ?? 0,
      actualDurationSeconds: data['actualDurationSeconds'] as int? ?? 0,
      startedAtUtcMs: data['startedAtUtcMs'] as int?,
      finishedAtUtcMs: data['finishedAtUtcMs'] as int?,
      pickupLocality: _decodeLocality(data['pickupLocality']),
      destinationLocality: _decodeLocality(data['destinationLocality']),
      valueReadFromScreen: data['valueReadFromScreen'] as bool? ?? false,
      adjustmentNeedsReview: data['adjustmentNeedsReview'] as bool? ?? false,
      valueConfirmed: data['valueConfirmed'] as bool? ?? false,
      evidenceCode: data['evidenceCode'] as String?,
    );
  }

  Map<String, dynamic>? _encodeLocality(Locality? locality) {
    if (locality == null) return null;
    if (!locality.isValid) {
      throw ArgumentError(
        'Invalid locality; expected neighborhood, city and UF.',
      );
    }
    return {
      'neighborhood': locality.neighborhood.trim(),
      'municipality': locality.municipality.trim(),
      'stateCode': locality.stateCode,
    };
  }

  Locality? _decodeLocality(Object? raw) {
    if (raw == null) return null;
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid locality payload.');
    }
    final locality = Locality(
      neighborhood: raw['neighborhood'] as String? ?? '',
      municipality: raw['municipality'] as String? ?? '',
      stateCode: raw['stateCode'] as String? ?? '',
    );
    if (!locality.isValid) {
      throw const FormatException('Invalid locality fields.');
    }
    return locality;
  }
}
