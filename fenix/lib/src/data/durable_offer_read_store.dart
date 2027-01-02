import 'dart:convert';
import 'dart:io';

import '../application/offer_read_engine.dart';
import '../domain/money.dart';
import '../domain/trip.dart';

/// Transactional local store for offer-read results.
///
/// One JSON document, replaced atomically (write temp + flush + rename).
/// Keyed by appearanceId (or event id when identity is missing): persisting
/// the same key twice is a no-op, so a crash between persist and native ACK
/// retries safely. Only sanitized fields are stored: no passenger name, no
/// street address, locality is neighborhood/city/UF only.
class DurableOfferReadStore {
  DurableOfferReadStore(this.file);

  final File file;
  Map<String, Object?>? _cache;

  Future<Map<String, Object?>> _load() async {
    if (_cache != null) return _cache!;
    if (!await file.exists()) return _cache = <String, Object?>{};
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw const FormatException('Durable offer store is corrupt.');
    }
    return _cache = decoded.cast<String, Object?>();
  }

  Future<Set<String>> persistedKeys() async =>
      Set.unmodifiable((await _load()).keys);

  Future<bool> contains(String key) async => (await _load()).containsKey(key);

  /// Idempotent persist. Completes only after the atomic replace is flushed.
  Future<void> persist(String key, OfferReadResult result) async {
    final data = await _load();
    if (data.containsKey(key)) return;
    final next = {...data, key: _encode(result)};
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(next), flush: true);
    await tmp.rename(file.path);
    _cache = next;
  }

  Map<String, Object?> _encode(OfferReadResult r) => {
    'status': r.status.name,
    'issues': r.issues,
    if (r.offer != null) 'offer': _encodeOffer(r.offer!),
  };

  Map<String, Object?> _encodeOffer(OfferSnapshot o) => {
    'captureId': o.captureId,
    'appearanceId': o.appearanceId,
    'platform': o.platform.name,
    'kind': o.kind.name,
    'capturedAtUtcMs': o.capturedAtUtcMs,
    'source': o.source.name,
    'fareCents': o.fare?.cents,
    'pickupDistanceMeters': o.pickupDistanceMeters,
    'tripDistanceMeters': o.tripDistanceMeters,
    'pickupDurationSeconds': o.pickupDurationSeconds,
    'tripDurationSeconds': o.tripDurationSeconds,
    'category': o.category,
    'pickupLocality': _encodeLocality(o.pickupLocality),
    'destinationLocality': _encodeLocality(o.destinationLocality),
    'extractionAmbiguous': o.extractionAmbiguous,
    'exclusiveProof': o.exclusiveProof,
  };

  Map<String, Object?>? _encodeLocality(Locality? l) => l == null
      ? null
      : {
          'neighborhood': l.neighborhood,
          'municipality': l.municipality,
          'stateCode': l.stateCode,
        };

  /// Decode a persisted result (recovery / audit). Null when absent.
  Future<OfferReadResult?> read(String key) async {
    final raw = (await _load())[key];
    if (raw is! Map) return null;
    final map = raw.cast<String, Object?>();
    final offerRaw = map['offer'];
    return OfferReadResult(
      status: OfferReadStatus.values.byName(map['status']! as String),
      issues: ((map['issues'] as List?) ?? const []).cast<String>(),
      offer: offerRaw is Map ? _decodeOffer(offerRaw.cast()) : null,
    );
  }

  OfferSnapshot _decodeOffer(Map<String, Object?> m) => OfferSnapshot(
    captureId: m['captureId']! as String,
    appearanceId: m['appearanceId']! as String,
    platform: RidePlatform.values.byName(m['platform']! as String),
    kind: OfferKind.values.byName(m['kind']! as String),
    capturedAtUtcMs: m['capturedAtUtcMs']! as int,
    source: CaptureSource.values.byName(m['source']! as String),
    fare: m['fareCents'] == null ? null : Money(m['fareCents']! as int),
    pickupDistanceMeters: m['pickupDistanceMeters'] as int?,
    tripDistanceMeters: m['tripDistanceMeters'] as int?,
    pickupDurationSeconds: m['pickupDurationSeconds'] as int?,
    tripDurationSeconds: m['tripDurationSeconds'] as int?,
    category: m['category'] as String?,
    pickupLocality: _decodeLocality(m['pickupLocality']),
    destinationLocality: _decodeLocality(m['destinationLocality']),
    extractionAmbiguous: m['extractionAmbiguous'] as bool? ?? false,
    exclusiveProof: m['exclusiveProof'] as bool? ?? false,
  );

  Locality? _decodeLocality(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, Object?>();
    return Locality(
      neighborhood: m['neighborhood']! as String,
      municipality: m['municipality']! as String,
      stateCode: m['stateCode']! as String,
    );
  }
}
