import '../domain/money.dart';
import '../domain/trip.dart';

/// Creates a completed, user-confirmed ride without pretending it came from
/// Uber/99 accessibility capture.
class ManualRideFactory {
  const ManualRideFactory();

  Ride create({
    required String id,
    required RidePlatform platform,
    required Money fare,
    required int pickupDistanceMeters,
    required int tripDistanceMeters,
    required int durationSeconds,
    required DateTime startedAt,
    required DateTime finishedAt,
    Locality? pickupLocality,
    Locality? destinationLocality,
  }) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Ride identity is required.');
    }
    if (!fare.isPositive) {
      throw ArgumentError.value(fare, 'fare', 'Fare must be positive.');
    }
    if (pickupDistanceMeters < 0 || pickupDistanceMeters > 2000000) {
      throw ArgumentError.value(
        pickupDistanceMeters,
        'pickupDistanceMeters',
      );
    }
    if (tripDistanceMeters <= 0 || tripDistanceMeters > 2000000) {
      throw ArgumentError.value(tripDistanceMeters, 'tripDistanceMeters');
    }
    if (durationSeconds <= 0 || durationSeconds > 86400) {
      throw ArgumentError.value(durationSeconds, 'durationSeconds');
    }
    if (startedAt.isAfter(finishedAt)) {
      throw ArgumentError('Ride start cannot be after ride completion.');
    }
    if (pickupLocality != null && !pickupLocality.isValid) {
      throw ArgumentError.value(pickupLocality, 'pickupLocality');
    }
    if (destinationLocality != null && !destinationLocality.isValid) {
      throw ArgumentError.value(destinationLocality, 'destinationLocality');
    }

    final startedAtUtcMs = startedAt.toUtc().millisecondsSinceEpoch;
    final finishedAtUtcMs = finishedAt.toUtc().millisecondsSinceEpoch;
    return Ride(
      id: id,
      platform: platform,
      status: RideStatus.completed,
      createdAtUtcMs: startedAtUtcMs,
      updatedAtUtcMs: finishedAtUtcMs,
      captureId: 'manual-$id',
      isAutomatic: false,
      category: 'manual',
      offeredFare: fare,
      finalFare: fare,
      pickupDistanceMeters: pickupDistanceMeters,
      tripDistanceMeters: tripDistanceMeters,
      estimatedDurationSeconds: durationSeconds,
      actualDurationSeconds: durationSeconds,
      startedAtUtcMs: startedAtUtcMs,
      finishedAtUtcMs: finishedAtUtcMs,
      pickupLocality: pickupLocality,
      destinationLocality: destinationLocality,
      valueConfirmed: true,
      evidenceCode: 'manual_user_confirmed',
    );
  }
}
