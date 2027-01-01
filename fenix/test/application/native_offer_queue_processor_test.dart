Warning: Package resolution error when reading "analysis_options.yaml" file for "test/application/native_offer_queue_processor_test.dart":
Failed to resolve package URI "package:flutter_lints/flutter.yaml" in include at "/home/runner/work/flutter-controle-app/flutter-controle-app/fenix/analysis_options.yaml".
import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/application/native_offer_queue_processor.dart';
import 'package:controle_fenix/src/application/offer_read_engine.dart';
import 'package:controle_fenix/src/platform/native_reader_gateway.dart';

class FakeNativeQueue implements NativeReaderQueuePort {
  FakeNativeQueue(this.events);

  final List<NativeReaderEvent> events;
  final Set<String> acknowledged = <String>{};

  @override
  Future<List<NativeReaderEvent>> peek() async =>
      List<NativeReaderEvent>.unmodifiable(events);

  @override
  Future<void> confirmProcessed(Iterable<String> eventIds) async {
    final ids = eventIds.toSet();
    acknowledged.addAll(ids);
    events.removeWhere((event) => ids.contains(event.id));
  }
}

void main() {
  const capturedAt = 1798837200000;

  NativeReaderEvent offerEvent({
    required String id,
    String captureOrigin = 'arvore',
    int occurredAtUtcMs = capturedAt,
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
    id: id,
    occurredAtUtcMs: occurredAtUtcMs,
    packageName: 'com.ubercab.driver',
    textLines: lines,
    captureId: 'capture-1',
    appearanceId: 'appearance-1',
    identityOrigin: 'card',
    offerType: 'exclusiva',
    captureOrigin: captureOrigin,
    phase: 'oferta',
  );

  test(
    'keeps incomplete card events queued until OCR completes the read',
    () async {
      final tree = offerEvent(
        id: 'tree-1',
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          'Exclusivo',
          'Aceitar',
        ],
      );
      final ocr = offerEvent(id: 'ocr-1', captureOrigin: 'ocr');
      final queue = FakeNativeQueue([tree]);
      final persisted = <String, OfferReadResult>{};
      final processor = NativeOfferQueueProcessor(
        queue: queue,
        persist: (key, result) async => persisted[key] = result,
      );

      final first = await processor.drain(nowUtcMs: capturedAt + 1000);
      expect(first.deferredAppearances, 1);
      expect(first.acknowledgedEventIds, isEmpty);
      expect(queue.events.map((event) => event.id), ['tree-1']);

      queue.events.add(ocr);
      final second = await processor.drain(nowUtcMs: capturedAt + 2000);

      expect(second.persistedOffers, 1);
      expect(second.acknowledgedEventIds, {'tree-1', 'ocr-1'});
      expect(queue.acknowledged, {'tree-1', 'ocr-1'});
      expect(persisted, hasLength(1));
      expect(persisted['appearance-1']!.readyForAcceptance, isTrue);
    },
  );

  test('late OCR in the same batch is processed before expiry', () async {
    final queue = FakeNativeQueue([
      offerEvent(
        id: 'tree-late',
        lines: const ['UberX', 'R\$ 18,50', '4 min (1,2 km)', 'Exclusivo'],
      ),
      offerEvent(id: 'ocr-late', captureOrigin: 'ocr'),
    ]);
    final persisted = <String, OfferReadResult>{};
    final processor = NativeOfferQueueProcessor(
      queue: queue,
      maxIncompleteAgeMs: 1000,
      persist: (key, result) async => persisted[key] = result,
    );

    final report = await processor.drain(nowUtcMs: capturedAt + 5000);

    expect(report.persistedOffers, 1);
    expect(report.expiredOffers, 0);
    expect(report.acknowledgedEventIds, {'tree-late', 'ocr-late'});
    expect(persisted['appearance-1']!.readyForAcceptance, isTrue);
  });

  test(
    'expires an incomplete appearance only after the configured age',
    () async {
      final queue = FakeNativeQueue([
        offerEvent(
          id: 'tree-expired',
          lines: const ['UberX', 'R\$ 18,50', '4 min (1,2 km)', 'Exclusivo'],
        ),
      ]);
      final persisted = <String, OfferReadResult>{};
      final processor = NativeOfferQueueProcessor(
        queue: queue,
        maxIncompleteAgeMs: 1000,
        persist: (key, result) async => persisted[key] = result,
      );

      final report = await processor.drain(nowUtcMs: capturedAt + 1001);

      expect(report.expiredOffers, 1);
      expect(report.acknowledgedEventIds, {'tree-expired'});
      expect(
        persisted['appearance-1']!.status,
        OfferReadStatus.expiredIncomplete,
      );
      expect(persisted['appearance-1']!.readyForAcceptance, isFalse);
    },
  );

  test(
    'persists a conflicting appearance before acknowledging its events',
    () async {
      final queue = FakeNativeQueue([
        offerEvent(
          id: 'tree-conflict',
          lines: const ['UberX', 'R\$ 18,50', '4 min (1,2 km)', 'Exclusivo'],
        ),
        offerEvent(
          id: 'ocr-conflict',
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
      ]);
      final persisted = <String, OfferReadResult>{};
      final processor = NativeOfferQueueProcessor(
        queue: queue,
        persist: (key, result) async => persisted[key] = result,
      );

      final report = await processor.drain(nowUtcMs: capturedAt + 1000);

      expect(report.conflictedOffers, 1);
      expect(report.acknowledgedEventIds, {'tree-conflict', 'ocr-conflict'});
      expect(
        persisted['appearance-1']!.status,
        OfferReadStatus.conflictingAppearance,
      );
    },
  );

  test('does not acknowledge lifecycle events in the offer reader', () async {
    final lifecycle = NativeReaderEvent(
      id: 'accepted-1',
      occurredAtUtcMs: capturedAt,
      packageName: 'com.ubercab.driver',
      textLines: const ['Corrida aceita'],
      captureId: 'cycle-intent-1',
      identityOrigin: 'intencao-aceite',
      phase: 'aceita',
    );
    final queue = FakeNativeQueue([lifecycle]);
    final processor = NativeOfferQueueProcessor(
      queue: queue,
      persist: (key, result) async {},
    );

    final report = await processor.drain(nowUtcMs: capturedAt + 1000);

    expect(report.unhandledEvents, 1);
    expect(report.acknowledgedEventIds, isEmpty);
    expect(queue.events, hasLength(1));
  });

  test('persistence failure leaves all native events unacknowledged', () async {
    final queue = FakeNativeQueue([offerEvent(id: 'tree-ready')]);
    final processor = NativeOfferQueueProcessor(
      queue: queue,
      persist: (key, result) async => throw StateError('Firestore unavailable'),
    );

    await expectLater(
      processor.drain(nowUtcMs: capturedAt + 1000),
      throwsA(isA<StateError>()),
    );
    expect(queue.acknowledged, isEmpty);
    expect(queue.events, hasLength(1));
  });
}
Formatted 1 file (1 changed) in 0.01 seconds.
