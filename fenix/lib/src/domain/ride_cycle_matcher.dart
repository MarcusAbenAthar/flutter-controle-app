import 'ride_lifecycle.dart';
import 'trip.dart';

enum RideTargetMatchStatus {
  matched,
  missingTarget,
  notFound,
  ambiguousTarget,
  platformMismatch,
  invalidState,
}

class RideTargetMatchResult {
  const RideTargetMatchResult(this.status, [this.cycle]);

  final RideTargetMatchStatus status;
  final RideCycle? cycle;

  bool get matched => status == RideTargetMatchStatus.matched;
}

/// Identity-only matcher. Never falls back to nearest timestamp, list
/// position, fare, distance or "only active cycle".
class RideCycleMatcher {
  const RideCycleMatcher();

  RideTargetMatchResult match({
    required Iterable<RideCycle> cycles,
    required String? targetCycleId,
    required RidePlatform platform,
    required CycleEventType eventType,
  }) {
    if (targetCycleId == null || targetCycleId.trim().isEmpty) {
      return const RideTargetMatchResult(RideTargetMatchStatus.missingTarget);
    }

    final matches = cycles
        .where((cycle) => cycle.id == targetCycleId)
        .toList();
    if (matches.isEmpty) {
      return const RideTargetMatchResult(RideTargetMatchStatus.notFound);
    }
    if (matches.length != 1) {
      return const RideTargetMatchResult(
        RideTargetMatchStatus.ambiguousTarget,
      );
    }

    final cycle = matches.single;
    if (cycle.platform != platform) {
      return const RideTargetMatchResult(
        RideTargetMatchStatus.platformMismatch,
      );
    }

    final validState = switch (eventType) {
      CycleEventType.started => cycle.state == CycleState.accepted,
      CycleEventType.completed => cycle.state == CycleState.inProgress,
      CycleEventType.cancelled =>
        cycle.state == CycleState.scheduled ||
            cycle.state == CycleState.accepted ||
            cycle.state == CycleState.inProgress,
      _ =>
        cycle.state != CycleState.completed &&
            cycle.state != CycleState.cancelled,
    };
    if (!validState) {
      return const RideTargetMatchResult(
        RideTargetMatchStatus.invalidState,
      );
    }
    return RideTargetMatchResult(RideTargetMatchStatus.matched, cycle);
  }
}
