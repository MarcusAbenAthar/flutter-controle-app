import '../domain/acceptance_policy.dart';
import '../domain/ride_lifecycle.dart';
import '../domain/trip.dart';

enum AcceptanceProcessingStatus {
  applied,
  invalidOffer,
  ambiguousOffer,
  rejectedByPolicy,
  rejectedByLifecycle,
}

class AcceptanceProcessingResult {
  const AcceptanceProcessingResult({
    required this.status,
    required this.cycle,
    this.reason,
    this.lifecycleStatus,
  });

  final AcceptanceProcessingStatus status;
  final RideCycle cycle;
  final String? reason;
  final CycleApplyStatus? lifecycleStatus;

  bool get accepted => status == AcceptanceProcessingStatus.applied;
}

/// Joins platform-owned offer evidence and the monotonic cycle reducer.
/// This use case has no Flutter, Firebase or Android dependency.
class RideAcceptanceProcessor {
  const RideAcceptanceProcessor({
    AcceptancePolicy policy = const AcceptancePolicy(),
    RideLifecycle lifecycle = const RideLifecycle(),
  }) : _policy = policy,
       _lifecycle = lifecycle;

  final AcceptancePolicy _policy;
  final RideLifecycle _lifecycle;

  AcceptanceProcessingResult process({
    required OfferSnapshot offer,
    required RideCycle cycle,
    required CycleEvent event,
  }) {
    if (offer.captureId.trim().isEmpty || offer.capturedAtUtcMs <= 0) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.invalidOffer,
        cycle: cycle,
        reason: 'invalid_offer_identity',
      );
    }

    if (offer.extractionAmbiguous) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.ambiguousOffer,
        cycle: cycle,
        reason: 'offer_extraction_ambiguous',
      );
    }

    final decision = _policy.evaluate(
      offer: offer,
      eventPlatform: event.platform,
      evidence: event.acceptanceEvidence,
      eventAtUtcMs: event.occurredAtUtcMs,
    );

    if (!decision.accepted) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.rejectedByPolicy,
        cycle: cycle,
        reason: decision.reason,
      );
    }

    if (event.type != CycleEventType.accepted) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.rejectedByPolicy,
        cycle: cycle,
        reason: 'acceptance_evidence_on_non_acceptance_event',
      );
    }

    final applied = _lifecycle.apply(cycle, event);
    if (!applied.changed) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.rejectedByLifecycle,
        cycle: cycle,
        reason: 'lifecycle_${applied.status.name}',
        lifecycleStatus: applied.status,
      );
    }

    return AcceptanceProcessingResult(
      status: AcceptanceProcessingStatus.applied,
      cycle: applied.cycle,
      reason: 'positive_platform_evidence',
      lifecycleStatus: applied.status,
    );
  }
}
