import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/application/ride_acceptance_processor.dart';
import 'package:controle_fenix/src/domain/acceptance_policy.dart';
import 'package:controle_fenix/src/domain/ride_lifecycle.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/domain/money.dart';

void main() {
  const processor = RideAcceptanceProcessor();
  const offer = OfferSnapshot(
    captureId: 'capture-uber-1',
    appearanceId: 'appearance-uber-1',
    platform: RidePlatform.uber,
    kind: OfferKind.exclusive,
    capturedAtUtcMs: 100000,
    source: CaptureSource.accessibilityTree,
    fare: Money(2450),
    tripDistanceMeters: 8200,
    exclusiveProof: true,
  );
  const cycle = RideCycle(
    id: 'cycle-1',
    platform: RidePlatform.uber,
    state: CycleState.candidate,
    createdAtUtcMs: 100000,
    updatedAtUtcMs: 100000,
  );

  CycleEvent acceptedEvent({
    String id = 'event-1',
    String appearanceId = 'appearance-uber-1',
    RidePlatform platform = RidePlatform.uber,
    AcceptanceEvidence evidence = AcceptanceEvidence.acceptedScreen,
    int at = 110000,
    CycleEventType type = CycleEventType.accepted,
  }) => CycleEvent(
    id: id,
    platform: platform,
    type: type,
    occurredAtUtcMs: at,
    targetCycleId: 'cycle-1',
    appearanceId: appearanceId,
    acceptanceEvidence: evidence,
  );

  test('positive platform evidence advances candidate exactly once', () {
    final result = processor.process(
      offer: offer,
      cycle: cycle,
      event: acceptedEvent(),
    );
    expect(result.accepted, isTrue);
    expect(result.cycle.state, CycleState.accepted);
    expect(result.cycle.processedEventIds, {'event-1'});
  });

  test('selection button, toast and disappearance never advance cycle', () {
    for (final evidence in [
      AcceptanceEvidence.offerButtonOnly,
      AcceptanceEvidence.toastOnly,
      AcceptanceEvidence.screenDisappeared,
      AcceptanceEvidence.unknown,
    ]) {
      final result = processor.process(
        offer: offer,
        cycle: cycle,
        event: acceptedEvent(evidence: evidence),
      );
      expect(result.status, AcceptanceProcessingStatus.rejectedByPolicy);
      expect(result.cycle.state, CycleState.candidate);
    }
  });

  test('ambiguous and invalid offers are rejected before lifecycle', () {
    final ambiguous = processor.process(
      offer: const OfferSnapshot(
        captureId: 'capture-ambiguous',
        appearanceId: 'appearance-ambiguous',
        platform: RidePlatform.uber,
        kind: OfferKind.unknown,
        capturedAtUtcMs: 100000,
        source: CaptureSource.onDeviceOcr,
        fare: Money(1800),
        tripDistanceMeters: 6000,
        extractionAmbiguous: true,
      ),
      cycle: cycle,
      event: acceptedEvent(),
    );
    expect(ambiguous.status, AcceptanceProcessingStatus.ambiguousOffer);
    expect(ambiguous.cycle.state, CycleState.candidate);

    final invalid = processor.process(
      offer: const OfferSnapshot(
        captureId: '',
        appearanceId: 'appearance-invalid',
        platform: RidePlatform.uber,
        kind: OfferKind.exclusive,
        capturedAtUtcMs: 100000,
        source: CaptureSource.accessibilityTree,
      ),
      cycle: cycle,
      event: acceptedEvent(),
    );
    expect(invalid.status, AcceptanceProcessingStatus.invalidOffer);
  });

  test('wrong platform and expired offer cannot be matched', () {
    final wrongPlatform = processor.process(
      offer: offer,
      cycle: cycle,
      event: acceptedEvent(platform: RidePlatform.ninetyNine),
    );
    expect(wrongPlatform.status, AcceptanceProcessingStatus.rejectedByPolicy);
    expect(wrongPlatform.cycle.state, CycleState.candidate);

    final expired = processor.process(
      offer: offer,
      cycle: cycle,
      event: acceptedEvent(
        at: 100000 + const Duration(minutes: 11).inMilliseconds,
      ),
    );
    expect(expired.status, AcceptanceProcessingStatus.rejectedByPolicy);
  });

  test('duplicate event is rejected by lifecycle without mutation', () {
    final first = processor.process(
      offer: offer,
      cycle: cycle,
      event: acceptedEvent(),
    );
    final duplicate = processor.process(
      offer: offer,
      cycle: first.cycle,
      event: acceptedEvent(),
    );
    expect(first.accepted, isTrue);
    expect(duplicate.status, AcceptanceProcessingStatus.rejectedByLifecycle);
    expect(duplicate.cycle.state, CycleState.accepted);
  });

  test('exclusive offer requires positive exclusive proof', () {
    const unproven = OfferSnapshot(
      captureId: 'capture-unproven',
      appearanceId: 'appearance-unproven',
      platform: RidePlatform.uber,
      kind: OfferKind.exclusive,
      capturedAtUtcMs: 100000,
      source: CaptureSource.accessibilityTree,
      fare: Money(2450),
      tripDistanceMeters: 8200,
    );
    final result = processor.process(
      offer: unproven,
      cycle: cycle,
      event: acceptedEvent(appearanceId: 'appearance-unproven'),
    );
    expect(result.status, AcceptanceProcessingStatus.rejectedByPolicy);
    expect(result.reason, 'exclusive_offer_without_positive_proof');
  });

  test('retroactive acceptance requires explicit identity and confidence', () {
    const laterCycle = RideCycle(
      id: 'cycle-1',
      platform: RidePlatform.uber,
      state: CycleState.candidate,
      createdAtUtcMs: 100000,
      updatedAtUtcMs: 110000,
    );
    final accepted = processor.process(
      offer: offer,
      cycle: laterCycle,
      nowUtcMs: 120000,
      event: CycleEvent(
        id: 'retroactive-accepted',
        platform: RidePlatform.uber,
        type: CycleEventType.accepted,
        occurredAtUtcMs: 105000,
        targetCycleId: 'cycle-1',
        appearanceId: 'appearance-uber-1',
        acceptanceEvidence: AcceptanceEvidence.acceptedScreen,
        isRetroactive: true,
        confidence: 0.95,
        evaluatedAtUtcMs: 120000,
      ),
    );
    expect(accepted.accepted, isTrue);
    expect(accepted.cycle.state, CycleState.accepted);
    expect(accepted.cycle.updatedAtUtcMs, 110000);

    final lowConfidence = processor.process(
      offer: offer,
      cycle: laterCycle,
      nowUtcMs: 120000,
      event: const CycleEvent(
        id: 'retroactive-low-confidence',
        platform: RidePlatform.uber,
        type: CycleEventType.accepted,
        occurredAtUtcMs: 105000,
        targetCycleId: 'cycle-1',
        appearanceId: 'appearance-uber-1',
        acceptanceEvidence: AcceptanceEvidence.acceptedScreen,
        isRetroactive: true,
        confidence: 0.50,
        evaluatedAtUtcMs: 120000,
      ),
    );
    expect(
      lowConfidence.status,
      AcceptanceProcessingStatus.rejectedByRetroactivePolicy,
    );
  });

  test('acceptance evidence cannot be smuggled on another event type', () {
    final result = processor.process(
      offer: offer,
      cycle: cycle,
      event: acceptedEvent(type: CycleEventType.started),
    );
    expect(result.status, AcceptanceProcessingStatus.rejectedByLifecycle);
    expect(result.cycle.state, CycleState.candidate);
  });
}
