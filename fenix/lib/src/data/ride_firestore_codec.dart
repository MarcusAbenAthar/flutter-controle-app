import '../domain/money.dart';
import '../domain/trip.dart';

class RideFirestoreCodec {
  const RideFirestoreCodec();

  Map<String, dynamic> encode(Ride ride) {
    if (ride.id.trim().isEmpty) {
      throw ArgumentError.value(ride.id, 'ride.id', 'ID cannot be empty');
    }
    if (ride.isAutomatic) {
      final captureId = ride.captureId.trim();
      final appearanceId = ride.appearanceId?.trim();
      final cycleId = ride.cycleId?.trim();
      if (captureId.isEmpty ||
          appearanceId == null ||
          appearanceId.isEmpty ||
          cycleId == null ||
          cycleId.isEmpty ||
          captureId != ride.captureId ||
          appearanceId != ride.appearanceId?.trim() ||
          cycleId != ride.cycleId?.trim() ||
          captureId == appearanceId ||
          captureId == cycleId ||
          appearanceId == cycleId) {
        throw ArgumentError('Automatic rides require all three identities.');
      }
      if (ride.id != cycleId) {
        throw ArgumentError(
          'Automatic ride document ID must equal its trip-cycle ID.',
        );
      }
    }

    return {
      'schemaVersion': 2,
      'id': ride.id,
      'platform': ride.platform.name,
      'status': ride.status.name,
      'createdAtUtcMs': ride.createdAtUtcMs,
      'updatedAtUtcMs': ride.updatedAtUtcMs,
      'captureId': ride.captureId.trim(),
      'appearanceId': ride.appearanceId?.trim(),
      'cycleId': ride.cycleId?.trim(),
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

  Ride decode(String documentId, Map<String, dynamic> data) {
    final schemaVersion = data['schemaVersion'];
    if ((schemaVersion != 1 && schemaVersion != 2) ||
        data['id'] != documentId) {
      throw FormatException('Unsupported or inconsistent ride document.');
    }

    final captureId = data['captureId'] as String? ?? '';
    final appearanceId = data['appearanceId'] as String?;
    final cycleId = data['cycleId'] as String?;
    final isAutomatic = data['isAutomatic'] as bool? ?? false;
    final hasCompleteAutomaticIdentity =
        captureId.trim().isNotEmpty &&
        appearanceId?.trim().isNotEmpty == true &&
        cycleId?.trim().isNotEmpty == true &&
        captureId == captureId.trim() &&
        appearanceId == appearanceId?.trim() &&
        cycleId == cycleId?.trim() &&
        captureId.trim() != appearanceId?.trim() &&
        captureId.trim() != cycleId?.trim() &&
        appearanceId?.trim() != cycleId?.trim() &&
        cycleId == documentId;

    // v1 documents predate the three-part identity contract. Preserve their
    // history, but keep unverifiable automatic rides out of confirmed totals.
    final legacyAutomaticNeedsReview =
        schemaVersion == 1 && isAutomatic && !hasCompleteAutomaticIdentity;

    // A malformed v2 document violates the current write contract. Do not
    // silently reinterpret it as a legacy record.
    if (schemaVersion == 2 && isAutomatic && !hasCompleteAutomaticIdentity) {
      throw const FormatException(
        'Automatic ride is missing a valid capture/appearance/cycle identity.',
      );
    }

    final existingReview = data['adjustmentNeedsReview'] as bool? ?? false;
    final existingEvidence = data['evidenceCode'] as String?;

    return Ride(
      id: documentId,
      platform: RidePlatform.values.byName(data['platform'] as String),
      status: RideStatus.values.byName(data['status'] as String),
      createdAtUtcMs: data['createdAtUtcMs'] as int,
      updatedAtUtcMs: data['updatedAtUtcMs'] as int,
      captureId: captureId,
      appearanceId: appearanceId,
      cycleId: cycleId,
      isAutomatic: isAutomatic,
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
      adjustmentNeedsReview: existingReview || legacyAutomaticNeedsReview,
      valueConfirmed: legacyAutomaticNeedsReview
          ? false
          : data['valueConfirmed'] as bool? ?? false,
      evidenceCode: legacyAutomaticNeedsReview
          ? existingEvidence ?? 'legacy_identity_requires_review'
          : existingEvidence,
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
