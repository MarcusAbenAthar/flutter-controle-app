import 'daily_entry.dart';
import 'money.dart';
import 'trip.dart';

bool _isValidDate(String value) {
  final match = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$').firstMatch(value);
  if (match == null) return false;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final parsed = DateTime.tryParse(value);
  return parsed != null &&
      parsed.year == year &&
      parsed.month == month &&
      parsed.day == day;
}

enum LegacyIncomeResolution { unresolved, confirmedDuplicate, supplemental }

class DayClosing {
  const DayClosing({
    required this.date,
    required this.finalOdometerMeters,
    this.initialOdometerMeters = 0,
    required this.confirmedAppGross,
    required this.rideCount,
    this.confirmedPrivateGross = Money.zero,
    this.manualAdditionalIncome = Money.zero,
    this.expenses = Money.zero,
    this.totalRideDistanceMeters = 0,
    this.appTripDistanceMeters = 0,
  });

  final String date;
  final int finalOdometerMeters;
  final int initialOdometerMeters;
  final Money confirmedAppGross;
  final Money confirmedPrivateGross;
  final Money manualAdditionalIncome;
  final Money expenses;
  final int rideCount;
  final int totalRideDistanceMeters;
  final int appTripDistanceMeters;

  Money get gross =>
      confirmedAppGross + confirmedPrivateGross + manualAdditionalIncome;

  Money get netResult => gross - expenses;

  int get odometerDistanceMeters => initialOdometerMeters > 0
      ? finalOdometerMeters - initialOdometerMeters
      : 0;

  void validate() {
    if (!_isValidDate(date) ||
        finalOdometerMeters < 0 ||
        finalOdometerMeters > 2000000000 ||
        initialOdometerMeters < 0 ||
        initialOdometerMeters > 2000000000 ||
        (initialOdometerMeters > 0 &&
            finalOdometerMeters < initialOdometerMeters) ||
        confirmedAppGross.isNegative ||
        confirmedPrivateGross.isNegative ||
        manualAdditionalIncome.isNegative ||
        expenses.isNegative ||
        rideCount < 0 ||
        rideCount > 10000 ||
        totalRideDistanceMeters < 0 ||
        totalRideDistanceMeters > 2000000 ||
        appTripDistanceMeters < 0 ||
        appTripDistanceMeters > 2000000) {
      throw ArgumentError('Invalid day closing');
    }
  }

  /// Uses completed, confirmed ride records as the only source for ride
  /// revenue. DailyEntry income aggregates are legacy/manual totals and are
  /// deliberately not added: doing so could count the same ride twice.
  /// Their presence blocks finalization until a user explicitly reconciles
  /// them as non-ride supplemental income or confirms they are duplicates.
  static DayClosingPreview reconcile({
    required String date,
    required Iterable<Ride> rides,
    required DailyEntry? entry,
    required int finalOdometerMeters,
    int initialOdometerMeters = 0,
    LegacyIncomeResolution appLegacyIncomeResolution =
        LegacyIncomeResolution.unresolved,
    LegacyIncomeResolution privateLegacyIncomeResolution =
        LegacyIncomeResolution.unresolved,
    DateTime? now,
  }) {
    if (!_isValidDate(date)) throw ArgumentError.value(date, 'date');
    if (finalOdometerMeters < 0 ||
        finalOdometerMeters > 2000000000 ||
        initialOdometerMeters < 0 ||
        initialOdometerMeters > 2000000000 ||
        (initialOdometerMeters > 0 &&
            finalOdometerMeters < initialOdometerMeters)) {
      throw ArgumentError.value(date, 'finalOdometerMeters');
    }

    final localNow = (now ?? DateTime.now()).toLocal();
    final dayStart = DateTime.parse(date);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final seenIds = <String>{};
    var appGrossCents = 0;
    var privateGrossCents = 0;
    var appCount = 0;
    var privateCount = 0;
    var appTripMeters = 0;
    var totalRideMeters = 0;

    for (final ride in rides) {
      if (!ride.contributesToConfirmedGross ||
          ride.finishedAtUtcMs == null ||
          ride.finishedAtUtcMs! <= 0 ||
          ride.id.trim().isEmpty ||
          !seenIds.add(ride.id)) {
        continue;
      }

      final finishedAt = DateTime.fromMillisecondsSinceEpoch(
        ride.finishedAtUtcMs!,
        isUtc: true,
      ).toLocal();
      if (finishedAt.isAfter(localNow) ||
          finishedAt.isBefore(dayStart) ||
          !finishedAt.isBefore(dayEnd)) {
        continue;
      }

      totalRideMeters += ride.pickupDistanceMeters + ride.tripDistanceMeters;
      if (ride.platform == RidePlatform.private) {
        privateGrossCents += ride.finalFare.cents;
        privateCount++;
      } else {
        appGrossCents += ride.finalFare.cents;
        appCount++;
        appTripMeters += ride.tripDistanceMeters;
      }
    }

    final legacyAppIncome = entry?.appGross ?? Money.zero;
    final legacyPrivateIncome = entry?.privateAndBonusIncome ?? Money.zero;
    final legacyIncomeNeedsReview =
        (legacyAppIncome.isPositive &&
            appLegacyIncomeResolution == LegacyIncomeResolution.unresolved) ||
        (legacyPrivateIncome.isPositive &&
            privateLegacyIncomeResolution == LegacyIncomeResolution.unresolved);
    final manualAdditionalIncome = Money(
      (legacyAppIncome.isPositive &&
                  appLegacyIncomeResolution ==
                      LegacyIncomeResolution.supplemental
              ? legacyAppIncome.cents
              : 0) +
          (legacyPrivateIncome.isPositive &&
                  privateLegacyIncomeResolution ==
                      LegacyIncomeResolution.supplemental
              ? legacyPrivateIncome.cents
              : 0),
    );
    final closing = DayClosing(
      date: date,
      finalOdometerMeters: finalOdometerMeters,
      initialOdometerMeters: initialOdometerMeters,
      confirmedAppGross: Money(appGrossCents),
      confirmedPrivateGross: Money(privateGrossCents),
      manualAdditionalIncome: manualAdditionalIncome,
      expenses: entry?.expenses ?? Money.zero,
      rideCount: appCount + privateCount,
      totalRideDistanceMeters: totalRideMeters,
      appTripDistanceMeters: appTripMeters,
    );
    closing.validate();

    return DayClosingPreview(
      closing: closing,
      appRideCount: appCount,
      privateRideCount: privateCount,
      legacyIncomeNeedsReview: legacyIncomeNeedsReview,
      hasExpenseEntry: entry != null,
    );
  }
}

class DayClosingPreview {
  const DayClosingPreview({
    required this.closing,
    required this.appRideCount,
    required this.privateRideCount,
    required this.legacyIncomeNeedsReview,
    required this.hasExpenseEntry,
  });

  final DayClosing closing;
  final int appRideCount;
  final int privateRideCount;
  final bool legacyIncomeNeedsReview;
  final bool hasExpenseEntry;

  bool get canFinalize => !legacyIncomeNeedsReview;
}
