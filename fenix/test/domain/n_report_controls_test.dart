import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/application/ride_acceptance_processor.dart';
import 'package:controle_fenix/src/application/ride_cycle_factory.dart';
import 'package:controle_fenix/src/application/ride_event_engine.dart';
import 'package:controle_fenix/src/application/ride_notification_projection.dart';
import 'package:controle_fenix/src/domain/acceptance_policy.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/offer_appearance_deduplicator.dart';
import 'package:controle_fenix/src/domain/ride_cycle_matcher.dart';
import 'package:controle_fenix/src/domain/ride_lifecycle.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const cycle = RideCycle(
    id: 'cycle-1',
    platform: RidePlatform.uber,
    state: CycleState.accepted,
    createdAtUtcMs: 100000,
    updatedAtUtcMs: 110000,
  );

  test('matcher refuses andamento without an explicit cycle target', () {
    final result = const RideCycleMatcher().match(
      cycles: [cycle],
      targetCycleId: null,
      platform: RidePlatform.uber,
      eventType: CycleEventType.started,
    );
    expect(result.status, RideTargetMatchStatus.missingTarget);
  });

  test('matcher resolves only the exact target and platform', () {
    final matcher = const RideCycleMatcher();
    final match = matcher.match(
      cycles: [cycle],
      targetCycleId: 'cycle-1',
      platform: RidePlatform.uber,
      eventType: CycleEventType.started,
    );
    expect(match.matched, isTrue);
    expect(match.cycle?.id, 'cycle-1');

    final wrongPlatform = matcher.match(
      cycles: [cycle],
      targetCycleId: 'cycle-1',
      platform: RidePlatform.ninetyNine,
      eventType: CycleEventType.started,
    );
    expect(wrongPlatform.status, RideTargetMatchStatus.platformMismatch);
  });

  test('two identical card structures remain distinct appearances', () {
    const first = OfferSnapshot(
      captureId: 'capture-1',
      appearanceId: 'appearance-1',
      platform: RidePlatform.uber,
      kind: OfferKind.radar,
      capturedAtUtcMs: 100000,
      source: CaptureSource.accessibilityTree,
      fare: Money(2500),
      tripDistanceMeters: 8000,
    );
    const second = OfferSnapshot(
      captureId: 'capture-2',
      appearanceId: 'appearance-2',
      platform: RidePlatform.uber,
      kind: OfferKind.radar,
      capturedAtUtcMs: 200000,
      source: CaptureSource.accessibilityTree,
      fare: Money(2500),
      tripDistanceMeters: 8000,
    );
    expect(first.structuralFingerprint, second.structuralFingerprint);
    final deduplicator = OfferAppearanceDeduplicator();
    expect(deduplicator.register(first), AppearanceRegistration.registered);
    expect(deduplicator.register(second), AppearanceRegistration.registered);
    expect(deduplicator.register(first), AppearanceRegistration.duplicate);
  });

  test(
    'notification is emitted only from an applied central-engine result',
    () {
      const projection = RideNotificationProjection();
      const approved = AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.applied,
        cycle: cycle,
        lifecycleStatus: CycleApplyStatus.applied,
      );
      const rejected = AcceptanceProcessingResult(
        status: AcceptanceProcessingStatus.rejectedByLifecycle,
        cycle: cycle,
        lifecycleStatus: CycleApplyStatus.rejectedTransition,
      );
      expect(projection.project(approved), RideNotificationKind.accepted);
      expect(projection.project(rejected), isNull);
    },
  );

  test('central engine alone authorizes notification projection', () {
    const offer = OfferSnapshot(
      captureId: 'capture-engine',
      appearanceId: 'appearance-engine',
      platform: RidePlatform.uber,
      kind: OfferKind.radar,
      capturedAtUtcMs: 100000,
      source: CaptureSource.accessibilityTree,
      fare: Money(2200),
      tripDistanceMeters: 7000,
    );
    const candidate = RideCycle(
      id: 'cycle-engine',
      platform: RidePlatform.uber,
      state: CycleState.candidate,
      createdAtUtcMs: 100000,
      updatedAtUtcMs: 100000,
    );
    const engine = RideEventEngine();
    final accepted = engine.process(
      offer: offer,
      cycles: [candidate],
      event: const CycleEvent(
        id: 'event-engine',
        platform: RidePlatform.uber,
        type: CycleEventType.accepted,
        occurredAtUtcMs: 110000,
        targetCycleId: 'cycle-engine',
        appearanceId: 'appearance-engine',
        acceptanceEvidence: AcceptanceEvidence.acceptedScreen,
      ),
    );
    expect(accepted.applied, isTrue);
    expect(accepted.notification, RideNotificationKind.accepted);

    final noTarget = engine.process(
      offer: offer,
      cycles: [candidate],
      event: const CycleEvent(
        id: 'event-no-target',
        platform: RidePlatform.uber,
        type: CycleEventType.started,
        occurredAtUtcMs: 120000,
      ),
    );
    expect(noTarget.status, RideEngineStatus.rejectedTarget);
    expect(noTarget.notification, isNull);
  });

  test('scheduled booking is centrally processed without a ride alert', () {
    const scheduledOffer = OfferSnapshot(
      captureId: 'capture-scheduled-engine',
      appearanceId: 'appearance-scheduled-engine',
      platform: RidePlatform.uber,
      kind: OfferKind.scheduled,
      capturedAtUtcMs: 100000,
      source: CaptureSource.accessibilityTree,
      fare: Money(3500),
      tripDistanceMeters: 12000,
    );
    const candidate = RideCycle(
      id: 'cycle-scheduled-engine',
      platform: RidePlatform.uber,
      state: CycleState.candidate,
      createdAtUtcMs: 100000,
      updatedAtUtcMs: 100000,
    );
    final result = RideEventEngine().process(
      offer: scheduledOffer,
      cycles: [candidate],
      event: const CycleEvent(
        id: 'schedule-event',
        platform: RidePlatform.uber,
        type: CycleEventType.scheduled,
        occurredAtUtcMs: 110000,
        targetCycleId: 'cycle-scheduled-engine',
        appearanceId: 'appearance-scheduled-engine',
        acceptanceEvidence: AcceptanceEvidence.scheduledBookingConfirmed,
      ),
    );
    expect(result.applied, isTrue);
    expect(result.cycle?.state, CycleState.scheduled);
    expect(result.notification, isNull);
  });

  test('cycle factory creates identity independent of appearance IDs', () {
    final factory = RideCycleFactory();
    final first = factory.create(
      platform: RidePlatform.uber,
      createdAtUtcMs: 100000,
    );
    final second = factory.create(
      platform: RidePlatform.uber,
      createdAtUtcMs: 100001,
    );
    expect(first.id, isNot(second.id));
    expect(first.state, CycleState.candidate);
  });
}
