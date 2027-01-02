import '../domain/ride_lifecycle.dart';
import 'ride_acceptance_processor.dart';

enum RideNotificationKind { accepted, started }

/// Presentation-only projection. It has no API to approve or mutate a cycle.
/// Scheduled bookings are not completed rides and produce no ride alert.
class RideNotificationProjection {
  const RideNotificationProjection();

  RideNotificationKind? project(AcceptanceProcessingResult result) {
    if (!result.accepted ||
        result.lifecycleStatus != CycleApplyStatus.applied) {
      return null;
    }
    return switch (result.cycle.state) {
      CycleState.accepted => RideNotificationKind.accepted,
      CycleState.inProgress => RideNotificationKind.started,
      _ => null,
    };
  }
}
