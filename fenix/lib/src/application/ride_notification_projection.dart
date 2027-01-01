import '../domain/ride_lifecycle.dart';
import 'ride_acceptance_processor.dart';

enum RideNotificationKind {
  scheduled,
  accepted,
  started,
  completed,
  cancelled,
  review,
}

/// Presentation-only projection. It has no API to approve or mutate a cycle.
class RideNotificationProjection {
  const RideNotificationProjection();

  RideNotificationKind? project(AcceptanceProcessingResult result) {
    if (!result.accepted ||
        result.lifecycleStatus != CycleApplyStatus.applied) {
      return null;
    }
    return switch (result.cycle.state) {
      CycleState.scheduled => RideNotificationKind.scheduled,
      CycleState.accepted => RideNotificationKind.accepted,
      CycleState.inProgress => RideNotificationKind.started,
      CycleState.completed => RideNotificationKind.completed,
      CycleState.cancelled => RideNotificationKind.cancelled,
      CycleState.review => RideNotificationKind.review,
      CycleState.candidate => null,
    };
  }
}
