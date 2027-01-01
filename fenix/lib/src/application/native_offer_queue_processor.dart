Warning: Package resolution error when reading "analysis_options.yaml" file for "lib/src/application/native_offer_queue_processor.dart":
Failed to resolve package URI "package:flutter_lints/flutter.yaml" in include at "/home/runner/work/flutter-controle-app/flutter-controle-app/fenix/analysis_options.yaml".
import '../domain/trip.dart';
import '../platform/native_reader_gateway.dart';
import 'offer_read_engine.dart';

/// Persists a sanitized offer-read result under a stable idempotency key.
/// Implementations must complete only after the write is durably queued.
typedef PersistOfferRead = Future<void> Function(
  String idempotencyKey,
  OfferReadResult result,
);

class NativeOfferQueueReport {
  const NativeOfferQueueReport({
    required this.seenEvents,
    required this.persistedOffers,
    required this.conflictedOffers,
    required this.expiredOffers,
    required this.deferredAppearances,
    required this.unhandledEvents,
    required this.acknowledgedEventIds,
  });

  final int seenEvents;
  final int persistedOffers;
  final int conflictedOffers;
  final int expiredOffers;
  final int deferredAppearances;
  final int unhandledEvents;
  final Set<String> acknowledgedEventIds;
}

/// Drains native events without acknowledging an offer until its parsed
/// consequences have been durably persisted.
///
/// Incomplete reads stay in the native queue. When OCR later completes the
/// same appearance, both event IDs are acknowledged only after persistence.
/// Lifecycle phases are deliberately left untouched for the cycle processor.
class NativeOfferQueueProcessor {
  NativeOfferQueueProcessor({
    required NativeReaderQueuePort queue,
    required PersistOfferRead persist,
    OfferReadEngine? reader,
    this.maxIncompleteAgeMs = 10 * 60 * 1000,
  }) : _queue = queue,
       _persist = persist,
       _reader = reader ?? OfferReadEngine() {
    if (maxIncompleteAgeMs < 1) {
      throw ArgumentError.value(maxIncompleteAgeMs, 'maxIncompleteAgeMs');
    }
  }

  final NativeReaderQueuePort _queue;
  final PersistOfferRead _persist;
  final OfferReadEngine _reader;
  final int maxIncompleteAgeMs;

  Future<NativeOfferQueueReport> drain({required int nowUtcMs}) async {
    final events = await _queue.peek();
    final eventIdsByAppearance = <String, Set<String>>{};
    final firstSeenByAppearance = <String, int>{};
    final latestReadByAppearance = <String, OfferReadResult>{};
    final acknowledged = <String>{};

    var unhandledEvents = 0;

    // First read the entire batch. Do not expire a partial tree read before
    // seeing a later OCR event for the same appearance in this same batch.
    for (final event in events) {
      if (event.phase != 'oferta') {
        // Acceptance, start, pickup, completion and cancellation are handled
        // by the lifecycle processor. Never discard them in the card reader.
        unhandledEvents++;
        continue;
      }

      final result = _reader.read(event);
      final appearanceId = event.appearanceId;

      if (appearanceId == null ||
          result.status == OfferReadStatus.missingAppearanceIdentity ||
          result.status == OfferReadStatus.unsupportedPlatform ||
          result.status == OfferReadStatus.notOffer) {
        await _persist(event.id, result);
        acknowledged.add(event.id);
        continue;
      }

      eventIdsByAppearance
          .putIfAbsent(appearanceId, () => <String>{})
          .add(event.id);
      firstSeenByAppearance.update(
        appearanceId,
        (existing) =>
            existing < event.occurredAtUtcMs ? existing : event.occurredAtUtcMs,
        ifAbsent: () => event.occurredAtUtcMs,
      );
      latestReadByAppearance[appearanceId] = result;
    }

    var persistedOffers = 0;
    var conflictedOffers = 0;
    var expiredOffers = 0;
    final deferredAppearanceIds = <String>{};

    for (final entry in latestReadByAppearance.entries) {
      final appearanceId = entry.key;
      final result = entry.value;
      final eventIds = eventIdsByAppearance[appearanceId]!;

      if (result.status == OfferReadStatus.conflictingAppearance) {
        await _persist(appearanceId, result);
        acknowledged.addAll(eventIds);
        conflictedOffers++;
        continue;
      }

      if (_isUsable(result)) {
        await _persist(appearanceId, result);
        acknowledged.addAll(eventIds);
        persistedOffers++;
        continue;
      }

      final ageMs = nowUtcMs - firstSeenByAppearance[appearanceId]!;
      if (ageMs >= maxIncompleteAgeMs) {
        final expired = OfferReadResult(
          status: OfferReadStatus.expiredIncomplete,
          offer: result.offer,
          issues: [...result.issues, 'offer_read_expired'],
        );
        await _persist(appearanceId, expired);
        acknowledged.addAll(eventIds);
        expiredOffers++;
      } else {
        deferredAppearanceIds.add(appearanceId);
      }
    }

    if (acknowledged.isNotEmpty) {
      // If ACK fails, the same idempotent persistence is safely retried.
      await _queue.confirmProcessed(acknowledged);
    }

    return NativeOfferQueueReport(
      seenEvents: events.length,
      persistedOffers: persistedOffers,
      conflictedOffers: conflictedOffers,
      expiredOffers: expiredOffers,
      deferredAppearances: deferredAppearanceIds.length,
      unhandledEvents: unhandledEvents,
      acknowledgedEventIds: Set.unmodifiable(acknowledged),
    );
  }

  bool _isUsable(OfferReadResult result) {
    final offer = result.offer;
    return (result.status == OfferReadStatus.ready ||
            result.status == OfferReadStatus.updated ||
            result.status == OfferReadStatus.duplicate) &&
        offer != null &&
        offer.hasPlausibleIdentity &&
        !offer.extractionAmbiguous &&
        offer.kind != OfferKind.unknown;
  }
}
Formatted 1 file (1 changed) in 0.00 seconds.
