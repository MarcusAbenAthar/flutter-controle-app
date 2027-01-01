import 'dart:collection';

import '../domain/trip.dart';
import '../platform/native_reader_gateway.dart';
import '../platform/ride_offer_parser.dart';

enum OfferReadStatus {
  ready,
  incomplete,
  ambiguous,
  updated,
  duplicate,
  conflictingAppearance,
  expiredIncomplete,
  notOffer,
  unsupportedPlatform,
  missingAppearanceIdentity,
}

class OfferReadResult {
  const OfferReadResult({
    required this.status,
    this.offer,
    this.issues = const [],
  });

  final OfferReadStatus status;
  final OfferSnapshot? offer;
  final List<String> issues;

  bool get readyForAcceptance {
    final snapshot = offer;
    return (status == OfferReadStatus.ready ||
            status == OfferReadStatus.updated) &&
        snapshot != null &&
        snapshot.hasPlausibleIdentity &&
        !snapshot.extractionAmbiguous &&
        snapshot.kind != OfferKind.unknown;
  }
}

/// Accumulates successive reads of the same visual appearance.
///
/// Accessibility text and OCR may arrive as separate queue events carrying
/// the same capture identity. A second read is not automatically a duplicate:
/// it may complete a previously partial card. Conflicting values poison that
/// appearance rather than silently replacing a fare or trip metric.
class OfferReadEngine {
  OfferReadEngine({
    PlatformRideOfferParser parser = const PlatformRideOfferParser(),
    this.maxTrackedAppearances = 500,
  }) : _parser = parser {
    if (maxTrackedAppearances < 1) {
      throw ArgumentError.value(maxTrackedAppearances, 'maxTrackedAppearances');
    }
  }

  final PlatformRideOfferParser _parser;
  final int maxTrackedAppearances;
  final LinkedHashMap<String, OfferSnapshot> _appearances =
      LinkedHashMap<String, OfferSnapshot>();
  final Set<String> _conflicted = <String>{};

  OfferReadResult read(NativeReaderEvent event) {
    final parsed = _parser.parse(event);
    if (parsed.status != OfferParseStatus.parsed || parsed.offer == null) {
      final status = switch (parsed.status) {
        OfferParseStatus.notOffer => OfferReadStatus.notOffer,
        OfferParseStatus.unsupportedPlatform =>
          OfferReadStatus.unsupportedPlatform,
        OfferParseStatus.missingAppearanceIdentity =>
          OfferReadStatus.missingAppearanceIdentity,
        OfferParseStatus.parsed => OfferReadStatus.incomplete,
      };
      return OfferReadResult(status: status, issues: parsed.issues);
    }

    final incoming = parsed.offer!;
    final id = incoming.appearanceId;
    if (_conflicted.contains(id)) {
      return OfferReadResult(
        status: OfferReadStatus.conflictingAppearance,
        offer: _appearances[id],
        issues: [...parsed.issues, 'appearance_previously_conflicted'],
      );
    }

    final previous = _appearances[id];
    if (previous == null) {
      _remember(id, incoming);
      return _classify(incoming, parsed.issues);
    }

    if (_hasAmbiguousFields(parsed.issues)) {
      _conflicted.add(id);
      return OfferReadResult(
        status: OfferReadStatus.conflictingAppearance,
        offer: previous,
        issues: [...parsed.issues, 'supplemental_read_is_ambiguous'],
      );
    }

    final merged = _merge(previous, incoming);
    if (merged == null) {
      _conflicted.add(id);
      return OfferReadResult(
        status: OfferReadStatus.conflictingAppearance,
        offer: previous,
        issues: [...parsed.issues, 'appearance_field_conflict'],
      );
    }

    _remember(id, merged);
    if (_sameSnapshot(previous, merged)) {
      return OfferReadResult(
        status: OfferReadStatus.duplicate,
        offer: previous,
        issues: parsed.issues,
      );
    }

    final classified = _classify(
      merged,
      merged.extractionAmbiguous ? parsed.issues : const [],
    );
    return OfferReadResult(
      status: classified.status == OfferReadStatus.ready
          ? OfferReadStatus.updated
          : classified.status,
      offer: classified.offer,
      issues: classified.issues,
    );
  }

  OfferSnapshot? snapshotFor(String appearanceId) => _appearances[appearanceId];

  bool isConflicted(String appearanceId) => _conflicted.contains(appearanceId);

  void clear() {
    _appearances.clear();
    _conflicted.clear();
  }

  bool _hasAmbiguousFields(List<String> issues) => issues.any(
    (issue) =>
        issue.endsWith('_ambiguous') ||
        issue == 'fare_invalid' ||
        issue == 'fare_out_of_range',
  );

  OfferReadResult _classify(OfferSnapshot offer, List<String> issues) {
    final ambiguous = issues.any(
      (issue) =>
          issue.endsWith('_ambiguous') ||
          issue == 'fare_invalid' ||
          issue == 'fare_out_of_range',
    );
    if (ambiguous) {
      return OfferReadResult(
        status: OfferReadStatus.ambiguous,
        offer: offer,
        issues: issues,
      );
    }
    if (offer.extractionAmbiguous) {
      return OfferReadResult(
        status: OfferReadStatus.incomplete,
        offer: offer,
        issues: issues,
      );
    }
    if (!offer.hasPlausibleIdentity || offer.kind == OfferKind.unknown) {
      return OfferReadResult(
        status: OfferReadStatus.incomplete,
        offer: offer,
        issues: issues,
      );
    }
    return OfferReadResult(
      status: OfferReadStatus.ready,
      offer: offer,
      issues: issues,
    );
  }

  OfferSnapshot? _merge(OfferSnapshot old, OfferSnapshot next) {
    if (old.captureId != next.captureId ||
        old.appearanceId != next.appearanceId ||
        old.platform != next.platform ||
        old.capturedAtUtcMs != next.capturedAtUtcMs) {
      return null;
    }

    if (_conflicts(old.fare, next.fare) ||
        _conflicts(old.pickupDistanceMeters, next.pickupDistanceMeters) ||
        _conflicts(old.tripDistanceMeters, next.tripDistanceMeters) ||
        _conflicts(old.pickupDurationSeconds, next.pickupDurationSeconds) ||
        _conflicts(old.tripDurationSeconds, next.tripDurationSeconds) ||
        _conflicts(old.category, next.category) ||
        _conflicts(
          old.pickupLocality,
          next.pickupLocality,
          equals: _sameLocality,
        ) ||
        _conflicts(
          old.destinationLocality,
          next.destinationLocality,
          equals: _sameLocality,
        ) ||
        (old.kind != OfferKind.unknown &&
            next.kind != OfferKind.unknown &&
            old.kind != next.kind)) {
      return null;
    }

    final kind = old.kind == OfferKind.unknown ? next.kind : old.kind;
    final source = old.source == next.source
        ? old.source
        : CaptureSource.combined;
    return OfferSnapshot(
      captureId: old.captureId,
      appearanceId: old.appearanceId,
      platform: old.platform,
      kind: kind,
      capturedAtUtcMs: old.capturedAtUtcMs,
      source: source,
      fare: old.fare ?? next.fare,
      pickupDistanceMeters:
          old.pickupDistanceMeters ?? next.pickupDistanceMeters,
      tripDistanceMeters: old.tripDistanceMeters ?? next.tripDistanceMeters,
      pickupDurationSeconds:
          old.pickupDurationSeconds ?? next.pickupDurationSeconds,
      tripDurationSeconds: old.tripDurationSeconds ?? next.tripDurationSeconds,
      category: old.category ?? next.category,
      pickupLocality: old.pickupLocality ?? next.pickupLocality,
      destinationLocality: old.destinationLocality ?? next.destinationLocality,
      extractionAmbiguous: old.extractionAmbiguous && next.extractionAmbiguous,
      exclusiveProof: old.exclusiveProof || next.exclusiveProof,
    );
  }

  bool _conflicts<T>(
    T? oldValue,
    T? newValue, {
    bool Function(T oldValue, T newValue)? equals,
  }) {
    if (oldValue == null || newValue == null) return false;
    return !(equals?.call(oldValue, newValue) ?? oldValue == newValue);
  }

  bool _sameLocality(Locality oldValue, Locality newValue) =>
      oldValue.neighborhood.toLowerCase() ==
          newValue.neighborhood.toLowerCase() &&
      oldValue.municipality.toLowerCase() ==
          newValue.municipality.toLowerCase() &&
      oldValue.stateCode == newValue.stateCode;

  bool _sameSnapshot(OfferSnapshot a, OfferSnapshot b) =>
      a.captureId == b.captureId &&
      a.appearanceId == b.appearanceId &&
      a.platform == b.platform &&
      a.kind == b.kind &&
      a.capturedAtUtcMs == b.capturedAtUtcMs &&
      a.source == b.source &&
      a.fare == b.fare &&
      a.pickupDistanceMeters == b.pickupDistanceMeters &&
      a.tripDistanceMeters == b.tripDistanceMeters &&
      a.pickupDurationSeconds == b.pickupDurationSeconds &&
      a.tripDurationSeconds == b.tripDurationSeconds &&
      a.category == b.category &&
      _sameNullableLocality(a.pickupLocality, b.pickupLocality) &&
      _sameNullableLocality(a.destinationLocality, b.destinationLocality) &&
      a.extractionAmbiguous == b.extractionAmbiguous &&
      a.exclusiveProof == b.exclusiveProof;

  bool _sameNullableLocality(Locality? a, Locality? b) {
    if (a == null || b == null) return a == b;
    return _sameLocality(a, b);
  }

  void _remember(String id, OfferSnapshot offer) {
    _appearances.remove(id);
    _appearances[id] = offer;
    while (_appearances.length > maxTrackedAppearances) {
      final oldest = _appearances.keys.first;
      _appearances.remove(oldest);
      _conflicted.remove(oldest);
    }
  }
}
