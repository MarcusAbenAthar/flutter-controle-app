import 'money.dart';
import 'ride_metrics.dart';
import 'trip.dart';

enum RideReportPeriod { today, lastSevenDays, lastThirtyDays, allTime }

class RideReportTotals {
  const RideReportTotals({
    required this.rideCount,
    required this.gross,
    required this.tripDistanceMeters,
    required this.totalDistanceMeters,
    required this.durationSeconds,
  });

  final int rideCount;
  final Money gross;
  final int tripDistanceMeters;
  final int totalDistanceMeters;
  final int durationSeconds;

  Money? get revenuePerTripKm =>
      RideMetrics.farePerKm(fare: gross, distanceMeters: tripDistanceMeters);

  Money? get revenuePerTotalKm =>
      RideMetrics.farePerKm(fare: gross, distanceMeters: totalDistanceMeters);
}

class RideReportSummary {
  const RideReportSummary({
    required this.overall,
    required this.privateRides,
    required this.byPlatform,
  });

  /// Confirmed Uber and 99 totals. Private income is intentionally excluded.
  final RideReportTotals overall;
  final RideReportTotals privateRides;
  final Map<RidePlatform, RideReportTotals> byPlatform;

  factory RideReportSummary.calculate({
    required Iterable<Ride> rides,
    required DateTime now,
    required RideReportPeriod period,
  }) {
    final localNow = now.toLocal();
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final start = switch (period) {
      RideReportPeriod.today => today,
      RideReportPeriod.lastSevenDays => today.subtract(const Duration(days: 6)),
      RideReportPeriod.lastThirtyDays => today.subtract(
        const Duration(days: 29),
      ),
      RideReportPeriod.allTime => null,
    };

    final overall = _RideTotalsBuilder();
    final privateRides = _RideTotalsBuilder();
    final platforms = <RidePlatform, _RideTotalsBuilder>{};

    for (final ride in rides) {
      if (!ride.contributesToConfirmedGross) continue;

      final timestamp =
          ride.finishedAtUtcMs != null && ride.finishedAtUtcMs! > 0
          ? ride.finishedAtUtcMs!
          : ride.createdAtUtcMs;
      final occurredAt = DateTime.fromMillisecondsSinceEpoch(
        timestamp,
        isUtc: true,
      ).toLocal();
      if (occurredAt.isAfter(localNow)) continue;
      if (start != null && occurredAt.isBefore(start)) continue;
      if (period == RideReportPeriod.today &&
          !occurredAt.isBefore(today.add(const Duration(days: 1)))) {
        continue;
      }

      final duration = ride.actualDurationSeconds > 0
          ? ride.actualDurationSeconds
          : ride.estimatedDurationSeconds;
      if (ride.platform == RidePlatform.private) {
        privateRides.add(ride, duration);
      } else {
        overall.add(ride, duration);
      }
      platforms
          .putIfAbsent(ride.platform, () => _RideTotalsBuilder())
          .add(ride, duration);
    }

    return RideReportSummary(
      overall: overall.build(),
      privateRides: privateRides.build(),
      byPlatform: Map.unmodifiable({
        for (final entry in platforms.entries) entry.key: entry.value.build(),
      }),
    );
  }
}

class _RideTotalsBuilder {
  int rideCount = 0;
  int grossCents = 0;
  int tripDistanceMeters = 0;
  int totalDistanceMeters = 0;
  int durationSeconds = 0;

  void add(Ride ride, int duration) {
    rideCount++;
    grossCents += ride.finalFare.cents;
    tripDistanceMeters += ride.tripDistanceMeters;
    totalDistanceMeters += RideMetrics.getTotalDistanceMeters(
      pickupDistanceMeters: ride.pickupDistanceMeters,
      tripDistanceMeters: ride.tripDistanceMeters,
    );
    durationSeconds += duration;
  }

  RideReportTotals build() => RideReportTotals(
    rideCount: rideCount,
    gross: Money(grossCents),
    tripDistanceMeters: tripDistanceMeters,
    totalDistanceMeters: totalDistanceMeters,
    durationSeconds: durationSeconds,
  );
}
