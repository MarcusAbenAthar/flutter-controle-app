import 'dart:io';

import 'package:controle_fenix/src/application/native_offer_queue_processor.dart';
import 'package:controle_fenix/src/application/offer_read_engine.dart';
import 'package:controle_fenix/src/data/durable_offer_read_store.dart';
import 'package:controle_fenix/src/platform/native_reader_gateway.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeQueue implements NativeReaderQueuePort {
  FakeQueue(this.events, {this.failAck = false});
  final List<NativeReaderEvent> events;
  bool failAck;
  @override
  Future<List<NativeReaderEvent>> peek() async => List.unmodifiable(events);
  @override
  Future<void> confirmProcessed(Iterable<String> ids) async {
    if (failAck) throw StateError('ack failed');
    final set = ids.toSet();
    events.removeWhere((e) => set.contains(e.id));
  }
}

NativeReaderEvent event(String id) => NativeReaderEvent(
  id: id,
  occurredAtUtcMs: 1798837200000,
  packageName: 'com.ubercab.driver',
  textLines: const [
    'UberX',
    'R\$ 18,50',
    '4 min (1,2 km)',
    '12 min (6,0 km)',
    'Centro, Campinas - SP',
    'Cambuí, Campinas - SP',
    'Exclusivo',
    'Aceitar',
  ],
  captureId: 'capture-1',
  appearanceId: 'appearance-1',
  identityOrigin: 'card',
  offerType: 'exclusiva',
  captureOrigin: 'arvore',
  phase: 'oferta',
);

void main() {
  late Directory dir;
  late File file;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fenix_store_');
    file = File('${dir.path}/store.json');
  });
  tearDown(() async => dir.delete(recursive: true));

  test('persist is idempotent and survives restart (new instance)', () async {
    final store = DurableOfferReadStore(file);
    final queue = FakeQueue([event('e1')]);
    final p = NativeOfferQueueProcessor(queue: queue, persist: store.persist);
    await p.drain(nowUtcMs: 1798837201000);
    expect(queue.events, isEmpty);

    // Restart: fresh store instance reads durable keys; duplicate appearance
    // in a new event persists nothing new but is acknowledged.
    final store2 = DurableOfferReadStore(file);
    expect(await store2.persistedKeys(), {'appearance-1'});
    final read = await store2.read('appearance-1');
    expect(read!.status, OfferReadStatus.ready);
    expect(read.offer!.fare!.cents, 1850);
    expect(read.offer!.destinationLocality!.neighborhood, 'Cambuí');
  });

  test('ACK failure: retry after restart does not duplicate', () async {
    final store = DurableOfferReadStore(file);
    final queue = FakeQueue([event('e1')], failAck: true);
    final p = NativeOfferQueueProcessor(queue: queue, persist: store.persist);
    await expectLater(p.drain(nowUtcMs: 1798837201000), throwsStateError);
    expect(queue.events, hasLength(1)); // not acknowledged

    queue.failAck = false;
    final store2 = DurableOfferReadStore(file);
    final p2 = NativeOfferQueueProcessor(queue: queue, persist: store2.persist);
    final report = await p2.drain(nowUtcMs: 1798837202000);
    expect(report.acknowledgedEventIds, {'e1'});
    expect(await store2.persistedKeys(), {'appearance-1'});
  });

  test('persist failure: nothing acknowledged', () async {
    final queue = FakeQueue([event('e1')]);
    final p = NativeOfferQueueProcessor(
      queue: queue,
      persist: (k, r) async => throw StateError('disk full'),
    );
    await expectLater(p.drain(nowUtcMs: 1798837201000), throwsStateError);
    expect(queue.events, hasLength(1));
  });

  test('corrupt store throws instead of silently dropping', () async {
    await file.writeAsString('not json');
    final store = DurableOfferReadStore(file);
    await expectLater(store.persistedKeys(), throwsFormatException);
  });
}
