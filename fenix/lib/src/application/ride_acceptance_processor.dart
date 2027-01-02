import '../domain/acceptance_policy.dart';
import '../domain/ride_lifecycle.dart';
import '../domain/trip.dart';

enum AcceptanceProcessingStatus {
  applied,
  invalidOffer,
  ambiguousOffer,
  appearanceMismatch,
  rejectedByPolicy,
  rejectedByRetroactivePolicy,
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

/// Single domain entry point for observed, scheduled, accepted and lifecycle
/// events. Notifications are projections of this engine's result.
class RideAcceptanceProcessor {
  const RideAcceptanceProcessor({
    AcceptancePolicy policy = const AcceptancePolicy(),
    RideLifecycle lifecycle = const RideLifecycle(),
    RetroactiveEventPolicy retroactivePolicy = const RetroactiveEventPolicy(),
  }) : _policy = policy,
       _lifecycle = lifecycle,
       _retroactivePolicy = retroactivePolicy;

  final AcceptancePolicy _policy;
  final RideLifecycle _lifecycle;
  final RetroactiveEventPolicy _retroactivePolicy;

  AcceptanceProcessingResult process({
    required OfferSnapshot offer,
    required RideCycle cycle,
    required CycleEvent event,
    int? nowUtcMs,
  }) {
    if (!offer.hasPlausibleIdentity || offer.capturedAtUtcMs <= 0) {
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
    if (event.isRetroactive &&
        !_retroactivePolicy.allows(
          event: event,
          target: cycle,
          nowUtcMs: nowUtcMs ?? event.evaluatedAtUtcMs,
        )) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.rejectedByRetroactivePolicy,
        cycle: cycle,
        reason: 'retroactive_identity_or_confidence_invalid',
      );
    }
    if ((event.type == CycleEventType.accepted ||
            event.type == CycleEventType.scheduled ||
            event.type == CycleEventType.offerObserved) &&
        event.appearanceId != offer.appearanceId) {
      return AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.appearanceMismatch,
        cycle: cycle,
        reason: 'offer_appearance_mismatch',
      );
    }

    if (event.type == CycleEventType.accepted) {
      final decision = cycle.state == CycleState.scheduled
          ? _policy.evaluateScheduledAcceptance(
              offer: offer,
              eventPlatform: event.platform,
              evidence: event.acceptanceEvidence,
              eventAtUtcMs: event.occurredAtUtcMs,
            )
          : _policy.evaluate(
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
    } else if (event.type == CycleEventType.scheduled) {
      final decision = _policy.evaluateScheduled(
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
      reason: event.isRetroactive
          ? 'retroactive_identity_and_confidence_verified'
          : 'central_engine_transition',
      lifecycleStatus: applied.status,
    );
  }
}
