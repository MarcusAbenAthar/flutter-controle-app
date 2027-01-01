import 'trip.dart';

enum AcceptanceEvidence {
  acceptedScreen,
  tripStarted,
  platformConfirmedTransition,
  offerButtonOnly,
  toastOnly,
  screenDisappeared,
  scheduledBookingConfirmed,
  unknown,
}

class AcceptanceDecision {
  const AcceptanceDecision._(this.accepted, this.reason);

  const AcceptanceDecision.confirmed(String reason) : this._(true, reason);

  const AcceptanceDecision.rejected(String reason) : this._(false, reason);

  final bool accepted;
  final String reason;
}

/// Positive platform-owned evidence is mandatory. Offer selection, toast and
/// disappearance are not proof. Exclusive cards require separate proof too.
class AcceptancePolicy {
  const AcceptancePolicy();

  AcceptanceDecision evaluate({
    required OfferSnapshot offer,
    required RidePlatform eventPlatform,
    required AcceptanceEvidence evidence,
    required int eventAtUtcMs,
  }) {
    if (offer.platform != eventPlatform) {
      return const AcceptanceDecision.rejected('platform_mismatch');
    }
    if (offer.kind == OfferKind.exclusive && !offer.exclusiveProof) {
      return const AcceptanceDecision.rejected(
        'exclusive_offer_without_positive_proof',
      );
    }
    if (eventAtUtcMs < offer.capturedAtUtcMs - 60000) {
      return const AcceptanceDecision.rejected('event_before_offer');
    }
    if (eventAtUtcMs - offer.capturedAtUtcMs > 10 * 60 * 1000) {
      return const AcceptanceDecision.rejected('offer_expired');
    }

    return switch (evidence) {
      AcceptanceEvidence.acceptedScreen ||
      AcceptanceEvidence.tripStarted ||
      AcceptanceEvidence.platformConfirmedTransition =>
        const AcceptanceDecision.confirmed('positive_platform_evidence'),
      AcceptanceEvidence.offerButtonOnly => const AcceptanceDecision.rejected(
        'offer_selection_is_not_acceptance',
      ),
      AcceptanceEvidence.toastOnly => const AcceptanceDecision.rejected(
        'toast_is_not_unique_evidence',
      ),
      AcceptanceEvidence.screenDisappeared =>
        const AcceptanceDecision.rejected('disappearance_is_not_evidence'),
      AcceptanceEvidence.scheduledBookingConfirmed =>
        const AcceptanceDecision.rejected('scheduled_evidence_on_acceptance'),
      AcceptanceEvidence.unknown => const AcceptanceDecision.rejected(
        'insufficient_evidence',
      ),
    };
  }

  AcceptanceDecision evaluateScheduled({
    required OfferSnapshot offer,
    required RidePlatform eventPlatform,
    required AcceptanceEvidence evidence,
    required int eventAtUtcMs,
  }) {
    if (offer.platform != eventPlatform) {
      return const AcceptanceDecision.rejected('platform_mismatch');
    }
    if (offer.kind != OfferKind.scheduled) {
      return const AcceptanceDecision.rejected('not_a_scheduled_offer');
    }
    if (eventAtUtcMs < offer.capturedAtUtcMs - 60000 ||
        eventAtUtcMs - offer.capturedAtUtcMs > 10 * 60 * 1000) {
      return const AcceptanceDecision.rejected(
        'scheduled_offer_outside_window',
      );
    }
    if (evidence != AcceptanceEvidence.scheduledBookingConfirmed) {
      return const AcceptanceDecision.rejected(
        'scheduled_booking_not_confirmed',
      );
    }
    return const AcceptanceDecision.confirmed('platform_confirmed_schedule');
  }

  AcceptanceDecision evaluateScheduledAcceptance({
    required OfferSnapshot offer,
    required RidePlatform eventPlatform,
    required AcceptanceEvidence evidence,
    required int eventAtUtcMs,
  }) {
    if (offer.platform != eventPlatform ||
        eventAtUtcMs < offer.capturedAtUtcMs ||
        !_hasPositiveAcceptance(evidence)) {
      return const AcceptanceDecision.rejected(
        'scheduled_acceptance_unproven',
      );
    }
    return const AcceptanceDecision.confirmed(
      'scheduled_cycle_positive_acceptance',
    );
  }

  bool _hasPositiveAcceptance(AcceptanceEvidence evidence) =>
      evidence == AcceptanceEvidence.acceptedScreen ||
      evidence == AcceptanceEvidence.tripStarted ||
      evidence == AcceptanceEvidence.platformConfirmedTransition;
}
