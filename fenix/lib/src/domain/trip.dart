import 'money.dart';

enum RidePlatform { uber, ninetyNine, private }

enum RideStatus {
  scheduled,
  awaitingAcceptance,
  review,
  draft,
  completed,
  cancelled,
  discarded,
}

enum OfferKind { exclusive, radar, list, scheduled, unknown }

enum CaptureSource { accessibilityTree, onDeviceOcr, manual }

/// Geographic label only. Never store street, house number or passenger data.
class Locality {
  const Locality({
    required this.neighborhood,
    required this.municipality,
    required this.stateCode,
  });

  final String neighborhood;
  final String municipality;
  final String stateCode;

  bool get isValid =>
      neighborhood.trim().isNotEmpty &&
      municipality.trim().isNotEmpty &&
      RegExp(r'^[A-Z]{2}$').hasMatch(stateCode);
}

/// Immutable snapshot of one offer appearance. It is ephemeral until accepted.
class OfferSnapshot {
  const OfferSnapshot({
    required this.captureId,
    required this.platform,
    required this.kind,
    required this.capturedAtUtcMs,
    required this.source,
    this.fare,
    this.pickupDistanceMeters,
    this.tripDistanceMeters,
    this.pickupDurationSeconds,
    this.tripDurationSeconds,
    this.category,
    this.pickupLocality,
    this.destinationLocality,
    this.extractionAmbiguous = false,
  });

  final String captureId;
  final RidePlatform platform;
  final OfferKind kind;
  final int capturedAtUtcMs;
  final CaptureSource source;
  final Money? fare;
  final int? pickupDistanceMeters;
  final int? tripDistanceMeters;
  final int? pickupDurationSeconds;
  final int? tripDurationSeconds;
  final String? category;
  final Locality? pickupLocality;
  final Locality? destinationLocality;
  final bool extractionAmbiguous;

  bool get hasPlausibleIdentity =>
      captureId.isNotEmpty &&
      (fare?.isPositive ?? false) &&
      (tripDistanceMeters ?? 0) > 0;
}

/// Domain object deliberately has no passenger or full-address fields.
class Ride {
  const Ride({
    required this.id,
    required this.platform,
    required this.status,
    required this.createdAtUtcMs,
    required this.updatedAtUtcMs,
    required this.captureId,
    this.isAutomatic = false,
    this.category,
    this.offeredFare = Money.zero,
    this.finalFare = Money.zero,
    this.pickupDistanceMeters = 0,
    this.tripDistanceMeters = 0,
    this.estimatedDurationSeconds = 0,
    this.actualDurationSeconds = 0,
    this.startedAtUtcMs,
    this.finishedAtUtcMs,
    this.pickupLocality,
    this.destinationLocality,
    this.valueReadFromScreen = false,
    this.adjustmentNeedsReview = false,
    this.valueConfirmed = false,
    this.evidenceCode,
  });

  final String id;
  final RidePlatform platform;
  final RideStatus status;
  final int createdAtUtcMs;
  final int updatedAtUtcMs;
  final String captureId;
  final bool isAutomatic;
  final String? category;
  final Money offeredFare;
  final Money finalFare;
  final int pickupDistanceMeters;
  final int tripDistanceMeters;
  final int estimatedDurationSeconds;
  final int actualDurationSeconds;
  final int? startedAtUtcMs;
  final int? finishedAtUtcMs;
  final Locality? pickupLocality;
  final Locality? destinationLocality;
  final bool valueReadFromScreen;
  final bool adjustmentNeedsReview;
  final bool valueConfirmed;
  final String? evidenceCode;

  bool get contributesToConfirmedGross =>
      status == RideStatus.completed &&
      !adjustmentNeedsReview &&
      valueConfirmed &&
      finalFare.isPositive &&
      tripDistanceMeters > 0 &&
      (!isAutomatic ||
          (captureId.isNotEmpty &&
              appearanceId?.trim().isNotEmpty == true &&
              cycleId?.trim().isNotEmpty == true));

  Ride copyWith({
    RideStatus? status,
    Money? finalFare,
    int? tripDistanceMeters,
    int? actualDurationSeconds,
    int? startedAtUtcMs,
    int? finishedAtUtcMs,
    Locality? destinationLocality,
    bool? adjustmentNeedsReview,
    bool? valueConfirmed,
    String? evidenceCode,
    int? updatedAtUtcMs,
  }) {
    return Ride(
      id: id,
      platform: platform,
      status: status ?? this.status,
      createdAtUtcMs: createdAtUtcMs,
      updatedAtUtcMs: updatedAtUtcMs ?? this.updatedAtUtcMs,
      captureId: captureId,
      isAutomatic: isAutomatic,
      category: category,
      offeredFare: offeredFare,
      finalFare: finalFare ?? this.finalFare,
      pickupDistanceMeters: pickupDistanceMeters,
      tripDistanceMeters: tripDistanceMeters ?? this.tripDistanceMeters,
      estimatedDurationSeconds: estimatedDurationSeconds,
      actualDurationSeconds:
          actualDurationSeconds ?? this.actualDurationSeconds,
      startedAtUtcMs: startedAtUtcMs ?? this.startedAtUtcMs,
      finishedAtUtcMs: finishedAtUtcMs ?? this.finishedAtUtcMs,
      pickupLocality: pickupLocality,
      destinationLocality: destinationLocality ?? this.destinationLocality,
      valueReadFromScreen: valueReadFromScreen,
      adjustmentNeedsReview:
          adjustmentNeedsReview ?? this.adjustmentNeedsReview,
      valueConfirmed: valueConfirmed ?? this.valueConfirmed,
      evidenceCode: evidenceCode ?? this.evidenceCode,
    );
  }
}
