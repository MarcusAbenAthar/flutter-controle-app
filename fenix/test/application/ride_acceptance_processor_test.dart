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
    platform: RidePlatform.uber,
    kind: OfferKind.exclusive,
    capturedAtUtcMs: 100000,
    source: CaptureSource.accessibilityTree,
    fare: Money(2450),
    tripDistanceMeters: 8200,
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
    RidePlatform platform = RidePlatform.uber,
    AcceptanceEvidence evidence = AcceptanceEvidence.acceptedScreen,
    int at = 110000,
    CycleEventType type = CycleEventType.accepted,
  }) => CycleEvent(
    id: id,
    platform: platform,
    type: type,
    occurredAtUtcMs: at,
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
        platform: RidePlatform.uber,
        kind: OfferKind.unknown,
        capturedAtUtcMs: 100000,
        source: CaptureSource.onDeviceOcr,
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
    expect(
      wrongPlatform.status,
      AcceptanceProcessingStatus.rejectedByPolicy,
    );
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
    expect(
      duplicate.status,
      AcceptanceProcessingStatus.rejectedByLifecycle,
    );
    expect(duplicate.cycle.state, CycleState.accepted);
  });

  test('acceptance evidence cannot be smuggled on another event type', () {
    final result = processor.process(
      offer: offer,
      cycle: cycle,
      event: acceptedEvent(type: CycleEventType.started),
    );
    expect(result.status, AcceptanceProcessingStatus.rejectedByPolicy);
    expect(result.cycle.state, CycleState.candidate);
  });
}
