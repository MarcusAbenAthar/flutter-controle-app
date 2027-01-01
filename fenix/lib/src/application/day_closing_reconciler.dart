import '../domain/daily_entry.dart';
import '../domain/day_closing.dart';
import '../domain/trip.dart';
import 'financial_repository.dart';
import 'ride_repository.dart';

/// Application boundary that prevents local, unacknowledged Firestore writes
/// from being treated as confirmed financial facts.
class DayClosingReconciler {
  const DayClosingReconciler();

  DayClosingReconciliation reconcile({
    required String date,
    required Iterable<SyncedRide> rides,
    required SyncedValue<DailyEntry>? entry,
    required int finalOdometerMeters,
    LegacyIncomeResolution appLegacyIncomeResolution =
        LegacyIncomeResolution.unresolved,
    LegacyIncomeResolution privateLegacyIncomeResolution =
        LegacyIncomeResolution.unresolved,
    DateTime? now,
  }) {
    final rideValues = rides.toList(growable: false);
    final confirmedRides = rideValues
        .where((item) => !item.hasPendingWrites)
        .map((item) => item.ride);
    final confirmedEntry = entry != null && !entry.hasPendingWrites
        ? entry.value
        : null;
    final preview = DayClosing.reconcile(
      date: date,
      rides: confirmedRides,
      entry: confirmedEntry,
      finalOdometerMeters: finalOdometerMeters,
      appLegacyIncomeResolution: appLegacyIncomeResolution,
      privateLegacyIncomeResolution: privateLegacyIncomeResolution,
      now: now,
    );
    final pendingRideCount =
        rideValues.where((item) => item.hasPendingWrites).length;
    final pendingEntry = entry?.hasPendingWrites ?? false;
    return DayClosingReconciliation(
      preview: preview,
      pendingRideCount: pendingRideCount,
      hasPendingEntry: pendingEntry,
      hasCachedData: rideValues.any((item) => item.isFromCache) ||
          (entry?.isFromCache ?? false),
    );
  }
}

class DayClosingReconciliation {
  const DayClosingReconciliation({
    required this.preview,
    required this.pendingRideCount,
    required this.hasPendingEntry,
    required this.hasCachedData,
  });

  final DayClosingPreview preview;
  final int pendingRideCount;
  final bool hasPendingEntry;
  final bool hasCachedData;

  bool get canFinalize =>
      preview.canFinalize &&
      pendingRideCount == 0 &&
      !hasPendingEntry &&
      !hasCachedData;
}
