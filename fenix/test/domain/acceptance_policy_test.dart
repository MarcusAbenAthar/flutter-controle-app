import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/acceptance_policy.dart';
import 'package:controle_fenix/src/domain/money.dart';
import 'package:controle_fenix/src/domain/trip.dart';

void main() {
  const policy = AcceptancePolicy();
  const offer = OfferSnapshot(
    captureId: 'capture-1',
    appearanceId: 'appearance-1',
    platform: RidePlatform.ninetyNine,
    kind: OfferKind.list,
    capturedAtUtcMs: 100000,
    source: CaptureSource.accessibilityTree,
    fare: Money(1840),
    tripDistanceMeters: 7300,
  );

  test('99 list selection does not confirm a ride', () {
    final result = policy.evaluate(
      offer: offer,
      eventPlatform: RidePlatform.ninetyNine,
      evidence: AcceptanceEvidence.offerButtonOnly,
      eventAtUtcMs: 101000,
    );
    expect(result.accepted, isFalse);
    expect(result.reason, 'offer_selection_is_not_acceptance');
  });

  test('toast alone does not confirm a ride', () {
    final result = policy.evaluate(
      offer: offer,
      eventPlatform: RidePlatform.ninetyNine,
      evidence: AcceptanceEvidence.toastOnly,
      eventAtUtcMs: 101000,
    );
    expect(result.accepted, isFalse);
  });

  test('platform mismatch never matches a candidate', () {
    final result = policy.evaluate(
      offer: offer,
      eventPlatform: RidePlatform.uber,
      evidence: AcceptanceEvidence.acceptedScreen,
      eventAtUtcMs: 101000,
    );
    expect(result.accepted, isFalse);
  });

  test('positive acceptance evidence confirms within bounded window', () {
    final result = policy.evaluate(
      offer: offer,
      eventPlatform: RidePlatform.ninetyNine,
      evidence: AcceptanceEvidence.acceptedScreen,
      eventAtUtcMs: 110000,
    );
    expect(result.accepted, isTrue);
  });

  test('expired offer cannot be resurrected by late event', () {
    final result = policy.evaluate(
      offer: offer,
      eventPlatform: RidePlatform.ninetyNine,
      evidence: AcceptanceEvidence.tripStarted,
      eventAtUtcMs: 100000 + 10 * 60 * 1000 + 1,
    );
    expect(result.accepted, isFalse);
  });
}
