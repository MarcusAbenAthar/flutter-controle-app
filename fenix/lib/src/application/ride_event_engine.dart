import '../domain/ride_cycle_matcher.dart';
import '../domain/ride_lifecycle.dart';
import '../domain/trip.dart';
import 'ride_acceptance_processor.dart';
import 'ride_notification_projection.dart';

enum RideEngineStatus {
  applied,
  rejectedTarget,
  rejectedByProcessor,
}

class RideEngineResult {
  const RideEngineResult({
    required this.status,
    this.cycle,
    this.reason,
    this.notification,
    this.processingResult,
  });

  final RideEngineStatus status;
  final RideCycle? cycle;
  final String? reason;
  final RideNotificationKind? notification;
  final AcceptanceProcessingResult? processingResult;

  bool get applied => status == RideEngineStatus.applied;
}

/// Single routing point for scheduled, accepted and lifecycle events.
/// It resolves only explicit cycle IDs, invokes the central processor, then
/// derives a notification from the approved result. No notification can
/// approve a ride or select a target.
class RideEventEngine {
  const RideEventEngine({
    RideCycleMatcher matcher = const RideCycleMatcher(),
    RideAcceptanceProcessor processor = const RideAcceptanceProcessor(),
    RideNotificationProjection notifications =
        const RideNotificationProjection(),
  }) : _matcher = matcher,
       _processor = processor,
       _notifications = notifications;

  final RideCycleMatcher _matcher;
  final RideAcceptanceProcessor _processor;
  final RideNotificationProjection _notifications;

  RideEngineResult process({
    required OfferSnapshot offer,
    required Iterable<RideCycle> cycles,
    required CycleEvent event,
    int? nowUtcMs,
  }) {
    final match = _matcher.match(
      cycles: cycles,
      targetCycleId: event.targetCycleId,
      platform: event.platform,
      eventType: event.type,
    );
    if (!match.matched) {
      return RideEngineResult(
        status: RideEngineStatus.rejectedTarget,
        reason: 'target_${match.status.name}',
      );
    }

    final processed = _processor.process(
      offer: offer,
      cycle: match.cycle!,
      event: event,
      nowUtcMs: nowUtcMs,
    );
    if (!processed.accepted) {
      return RideEngineResult(
        status: RideEngineStatus.rejectedByProcessor,
        cycle: processed.cycle,
        reason: processed.reason,
        processingResult: processed,
      );
    }

    return RideEngineResult(
      status: RideEngineStatus.applied,
      cycle: processed.cycle,
      reason: processed.reason,
      notification: _notifications.project(processed),
      processingResult: processed,
    );
  }
}
