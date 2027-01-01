import 'acceptance_policy.dart';
import 'trip.dart';

enum CycleState {
  candidate,
  accepted,
  inProgress,
  completed,
  cancelled,
  review,
}

enum CycleEventType { accepted, started, completed, cancelled, needsReview }

class RideCycle {
  const RideCycle({
    required this.id,
    required this.platform,
    required this.state,
    required this.createdAtUtcMs,
    required this.updatedAtUtcMs,
    this.processedEventIds = const {},
  });

  final String id;
  final RidePlatform platform;
  final CycleState state;
  final int createdAtUtcMs;
  final int updatedAtUtcMs;
  final Set<String> processedEventIds;
}

class CycleEvent {
  const CycleEvent({
    required this.id,
    required this.platform,
    required this.type,
    required this.occurredAtUtcMs,
    this.acceptanceEvidence = AcceptanceEvidence.unknown,
  });

  final String id;
  final RidePlatform platform;
  final CycleEventType type;
  final int occurredAtUtcMs;
  final AcceptanceEvidence acceptanceEvidence;
}

enum CycleApplyStatus {
  applied,
  duplicate,
  rejectedPlatformMismatch,
  rejectedOutOfOrder,
  rejectedAcceptanceEvidence,
  rejectedTransition,
  rejectedInvalidEvent,
}

class CycleApplyResult {
  const CycleApplyResult(this.cycle, this.status);

  final RideCycle cycle;
  final CycleApplyStatus status;

  bool get changed => status == CycleApplyStatus.applied;
}

/// Deterministic, monotonic lifecycle reducer. It never infers acceptance
/// from a disappearing card, a toast, or an offer-selection button.
class RideLifecycle {
  const RideLifecycle();

  CycleApplyResult apply(RideCycle current, CycleEvent event) {
    if (event.id.trim().isEmpty || event.occurredAtUtcMs <= 0) {
      return CycleApplyResult(current, CycleApplyStatus.rejectedInvalidEvent);
    }
    if (current.processedEventIds.contains(event.id)) {
      return CycleApplyResult(current, CycleApplyStatus.duplicate);
    }
    if (event.platform != current.platform) {
      return CycleApplyResult(
        current,
        CycleApplyStatus.rejectedPlatformMismatch,
      );
    }
    if (event.occurredAtUtcMs < current.updatedAtUtcMs) {
      return CycleApplyResult(current, CycleApplyStatus.rejectedOutOfOrder);
    }

    final next = switch ((current.state, event.type)) {
      (CycleState.candidate, CycleEventType.accepted)
          when _hasPositiveAcceptance(event.acceptanceEvidence) &&
              event.occurredAtUtcMs >= current.createdAtUtcMs &&
              event.occurredAtUtcMs - current.createdAtUtcMs <=
                  const Duration(minutes: 10).inMilliseconds =>
        CycleState.accepted,
      (CycleState.accepted, CycleEventType.started) => CycleState.inProgress,
      (CycleState.inProgress, CycleEventType.completed) => CycleState.completed,
      (CycleState.accepted, CycleEventType.cancelled) ||
      (CycleState.inProgress, CycleEventType.cancelled) =>
        CycleState.cancelled,
      (CycleState.accepted, CycleEventType.needsReview) ||
      (CycleState.inProgress, CycleEventType.needsReview) =>
        CycleState.review,
      _ => null,
    };

    if (next == null) {
      final acceptanceAttempt = current.state == CycleState.candidate &&
          event.type == CycleEventType.accepted;
      return CycleApplyResult(
        current,
        acceptanceAttempt
            ? CycleApplyStatus.rejectedAcceptanceEvidence
            : CycleApplyStatus.rejectedTransition,
      );
    }

    return CycleApplyResult(
      RideCycle(
        id: current.id,
        platform: current.platform,
        state: next,
        createdAtUtcMs: current.createdAtUtcMs,
        updatedAtUtcMs: event.occurredAtUtcMs,
        processedEventIds: {...current.processedEventIds, event.id},
      ),
      CycleApplyStatus.applied,
    );
  }

  bool _hasPositiveAcceptance(AcceptanceEvidence evidence) =>
      evidence == AcceptanceEvidence.acceptedScreen ||
      evidence == AcceptanceEvidence.tripStarted ||
      evidence == AcceptanceEvidence.platformConfirmedTransition;
}
