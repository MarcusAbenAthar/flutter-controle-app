import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/application/offer_read_engine.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/platform/native_reader_gateway.dart';

void main() {
  NativeReaderEvent event({
    String captureId = 'capture-1',
    int occurredAtUtcMs = 1798837200000,
    String captureOrigin = 'arvore',
    String offerType = 'exclusiva',
    List<String> lines = const [
      'UberX',
      'R\$ 18,50',
      '4 min (1,2 km)',
      '12 min (6,0 km)',
      'Centro, Campinas - SP',
      'Cambuí, Campinas - SP',
      'Exclusivo',
      'Aceitar',
    ],
  }) => NativeReaderEvent(
    id: 'event-$captureId-$captureOrigin',
    occurredAtUtcMs: occurredAtUtcMs,
    packageName: 'com.ubercab.driver',
    textLines: lines,
    captureId: captureId,
    identityOrigin: 'card',
    offerType: offerType,
    captureOrigin: captureOrigin,
    phase: 'oferta',
  );

  test('OCR enriches the same appearance instead of being discarded', () {
    final engine = OfferReadEngine();
    final treeRead = engine.read(
      event(
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          'Exclusivo',
          'Aceitar',
        ],
      ),
    );

    expect(treeRead.status, OfferReadStatus.incomplete);
    expect(treeRead.readyForAcceptance, isFalse);

    final ocrRead = engine.read(
      event(
        captureOrigin: 'ocr',
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Exclusivo',
          'Aceitar',
        ],
      ),
    );

    expect(ocrRead.status, OfferReadStatus.updated);
    expect(ocrRead.readyForAcceptance, isTrue);
    expect(ocrRead.offer!.source, CaptureSource.combined);
    expect(ocrRead.offer!.tripDistanceMeters, 6000);
    expect(ocrRead.offer!.fare!.cents, 1850);
  });

  test('a clean OCR read can resolve an initially ambiguous card', () {
    final engine = OfferReadEngine();
    final first = engine.read(
      event(
        lines: const [
          'UberX',
          'R\$ 14,00',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );
    expect(first.status, OfferReadStatus.ambiguous);

    final second = engine.read(
      event(
        captureOrigin: 'ocr',
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );

    expect(second.status, OfferReadStatus.updated);
    expect(second.readyForAcceptance, isTrue);
    expect(second.offer!.fare!.cents, 1850);
  });

  test('ambiguous supplemental read cannot silently preserve a clean fare', () {
    final engine = OfferReadEngine();
    final first = engine.read(
      event(
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          'Exclusivo',
        ],
      ),
    );
    expect(first.status, OfferReadStatus.incomplete);

    final second = engine.read(
      event(
        captureOrigin: 'ocr',
        lines: const [
          'UberX',
          'R\$ 18,50',
          'R\$ 22,00',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );

    expect(second.status, OfferReadStatus.conflictingAppearance);
    expect(second.readyForAcceptance, isFalse);
  });

  test('repeated complete read is idempotent for one appearance', () {
    final engine = OfferReadEngine();
    final first = engine.read(event(captureOrigin: 'ocr'));
    final second = engine.read(event(captureOrigin: 'ocr'));

    expect(first.status, OfferReadStatus.ready);
    expect(second.status, OfferReadStatus.duplicate);
    expect(second.readyForAcceptance, isFalse);
    expect(second.offer!.fare!.cents, 1850);
  });

  test('conflicting fare for one appearance blocks that appearance', () {
    final engine = OfferReadEngine();
    final first = engine.read(event());
    expect(first.readyForAcceptance, isTrue);

    final conflict = engine.read(
      event(
        captureOrigin: 'ocr',
        lines: const [
          'UberX',
          'R\$ 22,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Exclusivo',
          'Aceitar',
        ],
      ),
    );

    expect(conflict.status, OfferReadStatus.conflictingAppearance);
    expect(conflict.readyForAcceptance, isFalse);
    expect(engine.isConflicted('capture-1'), isTrue);

    final later = engine.read(event());
    expect(later.status, OfferReadStatus.conflictingAppearance);
    expect(later.readyForAcceptance, isFalse);
  });

  test('identical card data in a later appearance remains a new offer', () {
    final engine = OfferReadEngine();
    final first = engine.read(event());
    final second = engine.read(
      event(
        captureId: 'capture-2',
        occurredAtUtcMs: 1798837300000,
      ),
    );

    expect(first.status, OfferReadStatus.ready);
    expect(second.status, OfferReadStatus.ready);
    expect(first.offer!.structuralFingerprint,
        second.offer!.structuralFingerprint);
    expect(first.offer!.appearanceId, isNot(second.offer!.appearanceId));
  });

  test('invalid event and non-offer phase never create an appearance', () {
    final engine = OfferReadEngine();
    final missingIdentity = engine.read(
      NativeReaderEvent(
        id: 'no-card-id',
        occurredAtUtcMs: 1798837200000,
        packageName: 'com.ubercab.driver',
        textLines: const ['UberX', 'R\$ 18,50'],
        identityOrigin: 'intencao-aceite',
        phase: 'oferta',
      ),
    );
    final notOffer = engine.read(
      NativeReaderEvent(
        id: 'not-an-offer',
        occurredAtUtcMs: 1798837200000,
        packageName: 'com.ubercab.driver',
        textLines: const ['Corrida aceita'],
        captureId: 'capture-cycle',
        identityOrigin: 'card',
        phase: 'aceita',
      ),
    );

    expect(missingIdentity.status, OfferReadStatus.missingAppearanceIdentity);
    expect(notOffer.status, OfferReadStatus.notOffer);
    expect(engine.snapshotFor('capture-cycle'), isNull);
  });
}
