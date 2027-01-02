import '../domain/daily_entry.dart';
import '../domain/day_closing.dart';
import 'financial_repository.dart';
import 'ride_repository.dart';
import 'sync_metadata.dart';

/// Application boundary that prevents local, unacknowledged Firestore writes
/// from being treated as confirmed financial facts.
class DayClosingReconciler {
  const DayClosingReconciler();

  DayClosingReconciliation reconcile({
    required String date,
    required SyncedCollection<SyncedRide> rides,
    required SyncedCollection<SyncedValue<DailyEntry>> entries,
    required int finalOdometerMeters,
    int initialOdometerMeters = 0,
    LegacyIncomeResolution appLegacyIncomeResolution =
        LegacyIncomeResolution.unresolved,
    LegacyIncomeResolution privateLegacyIncomeResolution =
        LegacyIncomeResolution.unresolved,
    DateTime? now,
  }) {
    final dayRides = rides.values
        .where((item) {
          final ride = item.ride;
          final timestamp =
              ride.finishedAtUtcMs != null && ride.finishedAtUtcMs! > 0
              ? ride.finishedAtUtcMs!
              : ride.createdAtUtcMs;
          final local = DateTime.fromMillisecondsSinceEpoch(
            timestamp,
            isUtc: true,
          ).toLocal();
          final key =
              '${local.year.toString().padLeft(4, '0')}-'
              '${local.month.toString().padLeft(2, '0')}-'
              '${local.day.toString().padLeft(2, '0')}';
          return key == date;
        })
        .toList(growable: false);

    final matchingEntries = entries.values
        .where((item) => item.value.date == date)
        .toList(growable: false);
    final dayEntry = matchingEntries.isEmpty ? null : matchingEntries.first;
    final confirmedRides = dayRides
        .where((item) => !item.hasPendingWrites)
        .map((item) => item.ride);
    final confirmedEntry = dayEntry != null && !dayEntry.hasPendingWrites
        ? dayEntry.value
        : null;

    final preview = DayClosing.reconcile(
      date: date,
      rides: confirmedRides,
      entry: confirmedEntry,
      finalOdometerMeters: finalOdometerMeters,
      initialOdometerMeters: initialOdometerMeters,
      appLegacyIncomeResolution: appLegacyIncomeResolution,
      privateLegacyIncomeResolution: privateLegacyIncomeResolution,
      now: now,
    );
    final pendingRideCount = dayRides
        .where((item) => item.hasPendingWrites)
        .length;
    final pendingEntry = dayEntry?.hasPendingWrites ?? false;
    final hasCachedData =
        rides.isFromCache ||
        entries.isFromCache ||
        dayRides.any((item) => item.isFromCache) ||
        (dayEntry?.isFromCache ?? false);

    return DayClosingReconciliation(
      preview: preview,
      pendingRideCount: pendingRideCount,
      hasPendingEntry: pendingEntry,
      hasCachedData: hasCachedData,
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
