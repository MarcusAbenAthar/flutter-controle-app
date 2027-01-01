import 'trip.dart';

enum AcceptanceEvidence {
  acceptedScreen,
  tripStarted,
  platformConfirmedTransition,
  offerButtonOnly,
  toastOnly,
  screenDisappeared,
  unknown,
}

class AcceptanceDecision {
  const AcceptanceDecision._(this.accepted, this.reason);

  const AcceptanceDecision.confirmed(String reason)
    : this._(true, reason);

  const AcceptanceDecision.rejected(String reason)
    : this._(false, reason);

  final bool accepted;
  final String reason;
}

/// A candidate can become a ride only with positive, platform-owned evidence.
/// "Selecionar", "Escolher", a toast alone, or disappearance are insufficient.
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
    if (eventAtUtcMs < offer.capturedAtUtcMs - 60000) {
      return const AcceptanceDecision.rejected('event_before_offer');
    }
    if (eventAtUtcMs - offer.capturedAtUtcMs > 10 * 60 * 1000) {
      return const AcceptanceDecision.rejected('offer_expired');
    }
    if (offer.kind == OfferKind.radar || offer.kind == OfferKind.list) {
      if (evidence == AcceptanceEvidence.offerButtonOnly) {
        return const AcceptanceDecision.rejected('offer_selection_is_not_acceptance');
      }
    }
    return switch (evidence) {
      AcceptanceEvidence.acceptedScreen ||
      AcceptanceEvidence.tripStarted ||
      AcceptanceEvidence.platformConfirmedTransition =>
        const AcceptanceDecision.confirmed('positive_platform_evidence'),
      AcceptanceEvidence.offerButtonOnly =>
        const AcceptanceDecision.rejected('offer_selection_is_not_acceptance'),
      AcceptanceEvidence.toastOnly =>
        const AcceptanceDecision.rejected('toast_is_not_unique_evidence'),
      AcceptanceEvidence.screenDisappeared =>
        const AcceptanceDecision.rejected('disappearance_is_not_evidence'),
      AcceptanceEvidence.unknown =>
        const AcceptanceDecision.rejected('insufficient_evidence'),
    };
  }
}
