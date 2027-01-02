import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/acceptance_policy.dart';
import 'package:controle_fenix/src/domain/ride_lifecycle.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const reducer = RideLifecycle();
  const initial = RideCycle(
    id: 'cycle-1',
    platform: RidePlatform.uber,
    state: CycleState.candidate,
    createdAtUtcMs: 100000,
    updatedAtUtcMs: 100000,
  );

  CycleEvent event(
    String id,
    CycleEventType type, {
    RidePlatform platform = RidePlatform.uber,
    int at = 110000,
    AcceptanceEvidence evidence = AcceptanceEvidence.unknown,
  }) => CycleEvent(
    id: id,
    platform: platform,
    type: type,
    occurredAtUtcMs: at,
    targetCycleId: 'cycle-1',
    appearanceId: 'appearance-1',
    acceptanceEvidence: evidence,
  );

  test('offer button, toast and disappearance cannot accept a ride', () {
    for (final evidence in [
      AcceptanceEvidence.offerButtonOnly,
      AcceptanceEvidence.toastOnly,
      AcceptanceEvidence.screenDisappeared,
      AcceptanceEvidence.unknown,
    ]) {
      final result = reducer.apply(
        initial,
        event(
          'evt-${evidence.name}',
          CycleEventType.accepted,
          evidence: evidence,
        ),
      );
      expect(result.status, CycleApplyStatus.rejectedAcceptanceEvidence);
      expect(result.cycle.state, CycleState.candidate);
    }
  });

  test('positive evidence accepts only on the same platform', () {
    final wrongPlatform = reducer.apply(
      initial,
      event(
        'wrong',
        CycleEventType.accepted,
        platform: RidePlatform.ninetyNine,
        evidence: AcceptanceEvidence.acceptedScreen,
      ),
    );
    expect(wrongPlatform.status, CycleApplyStatus.rejectedPlatformMismatch);

    final accepted = reducer.apply(
      initial,
      event(
        'accept',
        CycleEventType.accepted,
        evidence: AcceptanceEvidence.acceptedScreen,
      ),
    );
    expect(accepted.status, CycleApplyStatus.applied);
    expect(accepted.cycle.state, CycleState.accepted);
  });

  test('duplicate event IDs are idempotent', () {
    final accepted = reducer.apply(
      initial,
      event(
        'accept',
        CycleEventType.accepted,
        evidence: AcceptanceEvidence.acceptedScreen,
      ),
    );
    final duplicate = reducer.apply(
      accepted.cycle,
      event(
        'accept',
        CycleEventType.accepted,
        evidence: AcceptanceEvidence.acceptedScreen,
      ),
    );
    expect(duplicate.status, CycleApplyStatus.duplicate);
    expect(duplicate.cycle.processedEventIds, {'accept'});
  });

  test('out-of-order and terminal regressions are rejected', () {
    final accepted = reducer
        .apply(
          initial,
          event(
            'accept',
            CycleEventType.accepted,
            evidence: AcceptanceEvidence.platformConfirmedTransition,
          ),
        )
        .cycle;
    final started = reducer
        .apply(accepted, event('start', CycleEventType.started, at: 120000))
        .cycle;
    final completed = reducer
        .apply(started, event('finish', CycleEventType.completed, at: 130000))
        .cycle;
    expect(completed.state, CycleState.completed);
    expect(
      reducer
          .apply(
            completed,
            event('late-start', CycleEventType.started, at: 140000),
          )
          .status,
      CycleApplyStatus.rejectedTransition,
    );
    expect(
      reducer
          .apply(
            completed,
            event('older', CycleEventType.cancelled, at: 125000),
          )
          .status,
      CycleApplyStatus.rejectedOutOfOrder,
    );
  });

  test('andamento without an explicit target is rejected', () {
    final result = reducer.apply(
      initial,
      const CycleEvent(
        id: 'missing-target',
        platform: RidePlatform.uber,
        type: CycleEventType.started,
        occurredAtUtcMs: 120000,
      ),
    );
    expect(result.status, CycleApplyStatus.rejectedMissingTarget);
    expect(result.cycle.state, CycleState.candidate);
  });

  test('offer appearance IDs deduplicate without collapsing cycle IDs', () {
    final first = reducer.apply(
      initial,
      event('appearance-1', CycleEventType.offerObserved),
    );
    expect(first.status, CycleApplyStatus.applied);
    final duplicate = reducer.apply(
      first.cycle,
      event('appearance-2', CycleEventType.offerObserved),
    );
    expect(duplicate.status, CycleApplyStatus.duplicateAppearance);
    expect(duplicate.cycle.id, initial.id);
  });

  test('scheduled cycle advances through the same lifecycle reducer', () {
    final scheduled = reducer.apply(
      initial,
      event(
        'scheduled',
        CycleEventType.scheduled,
        evidence: AcceptanceEvidence.scheduledBookingConfirmed,
      ),
    );
    expect(scheduled.status, CycleApplyStatus.applied);
    expect(scheduled.cycle.state, CycleState.scheduled);
    final accepted = reducer.apply(
      scheduled.cycle,
      event(
        'scheduled-accepted',
        CycleEventType.accepted,
        at: 120000,
        evidence: AcceptanceEvidence.platformConfirmedTransition,
      ),
    );
    expect(accepted.status, CycleApplyStatus.applied);
    expect(accepted.cycle.state, CycleState.accepted);
  });

  test('an offer expires after ten minutes', () {
    final expired = reducer.apply(
      initial,
      event(
        'too-late',
        CycleEventType.accepted,
        at: 100000 + const Duration(minutes: 11).inMilliseconds,
        evidence: AcceptanceEvidence.acceptedScreen,
      ),
    );
    expect(expired.status, CycleApplyStatus.rejectedAcceptanceEvidence);
  });
}
