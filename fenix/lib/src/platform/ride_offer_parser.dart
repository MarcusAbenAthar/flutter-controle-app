import '../domain/brazilian_quantity_parser.dart';
import '../domain/money.dart';
import '../domain/money_parser.dart';
import '../domain/trip.dart';
import 'native_reader_gateway.dart';

enum OfferParseStatus {
  parsed,
  notOffer,
  unsupportedPlatform,
  missingAppearanceIdentity,
}

class OfferParseResult {
  const OfferParseResult({
    required this.status,
    this.offer,
    this.issues = const [],
  });

  final OfferParseStatus status;
  final OfferSnapshot? offer;
  final List<String> issues;

  bool get parsed => status == OfferParseStatus.parsed && offer != null;
}

/// Parses one native card appearance. It never chooses between multiple fares
/// or invents missing trip metrics; ambiguity remains explicit in the result.
class PlatformRideOfferParser {
  const PlatformRideOfferParser({
    BrazilianMoneyParser moneyParser = const BrazilianMoneyParser(),
    BrazilianQuantityParser quantityParser = const BrazilianQuantityParser(),
  }) : _moneyParser = moneyParser,
       _quantityParser = quantityParser;

  final BrazilianMoneyParser _moneyParser;
  final BrazilianQuantityParser _quantityParser;

  OfferParseResult parse(NativeReaderEvent event) {
    if (event.phase != 'oferta') {
      return const OfferParseResult(status: OfferParseStatus.notOffer);
    }

    final platform = switch (event.packageName) {
      'com.ubercab.driver' => RidePlatform.uber,
      'com.app99.driver' => RidePlatform.ninetyNine,
      _ => null,
    };
    if (platform == null) {
      return const OfferParseResult(
        status: OfferParseStatus.unsupportedPlatform,
      );
    }

    final appearanceId = event.appearanceId;
    if (appearanceId == null || appearanceId.trim().isEmpty) {
      return const OfferParseResult(
        status: OfferParseStatus.missingAppearanceIdentity,
      );
    }

    final lines = event.textLines;
    final fareTokens = <String>[];
    for (final line in lines) {
      fareTokens.addAll(
        RegExp(r'R\s*\$\s*[0-9][0-9.,]*', caseSensitive: false)
            .allMatches(line)
            .map((match) => match.group(0)!),
      );
    }

    final parsedFares = fareTokens
        .map(_moneyParser.parse)
        .whereType<Money>()
        .toList(growable: false);
    final fare = fareTokens.length == 1 && parsedFares.length == 1
        ? parsedFares.single
        : null;

    final durations = <int>[];
    final distances = <int>[];
    for (final line in lines) {
      for (final match in RegExp(
        r'([0-9]+(?:[.,][0-9]+)?)\s*(?:min|minuto|minutos)\b',
        caseSensitive: false,
      ).allMatches(line)) {
        final scaled = _quantityParser.parseScaled(
          match.group(1)!,
          scale: 2,
        );
        if (scaled != null) {
          durations.add((scaled * 60 / 100).round());
        }
      }
      for (final match in RegExp(
        r'([0-9]+(?:[.,][0-9]+)?)\s*km\b',
        caseSensitive: false,
      ).allMatches(line)) {
        final meters = _quantityParser.parseScaled(match.group(1)!, scale: 3);
        if (meters != null) distances.add(meters);
      }
    }

    final kind = switch (event.offerType) {
      'exclusiva' => OfferKind.exclusive,
      'radar' => OfferKind.radar,
      'lista' => OfferKind.list,
      'agendada' => OfferKind.scheduled,
      _ => OfferKind.unknown,
    };
    final category = _extractCategory(lines, platform);
    final issues = <String>[];
    if (fareTokens.length != 1 || parsedFares.length != 1) {
      issues.add(fareTokens.isEmpty ? 'fare_missing' : 'fare_ambiguous');
    }
    if (durations.length > 2) issues.add('duration_ambiguous');
    if (distances.length > 2) issues.add('distance_ambiguous');
    if (kind == OfferKind.unknown) issues.add('offer_kind_unproven');

    final source = event.captureOrigin?.toLowerCase().contains('ocr') == true
        ? CaptureSource.onDeviceOcr
        : CaptureSource.accessibilityTree;

    final offer = OfferSnapshot(
      captureId: event.captureId ?? '',
      appearanceId: appearanceId,
      platform: platform,
      kind: kind,
      capturedAtUtcMs: event.occurredAtUtcMs,
      source: source,
      fare: fare,
      pickupDistanceMeters: distances.isNotEmpty ? distances.first : null,
      tripDistanceMeters: distances.length > 1 ? distances[1] : null,
      pickupDurationSeconds: durations.isNotEmpty ? durations.first : null,
      tripDurationSeconds: durations.length > 1 ? durations[1] : null,
      category: category,
      extractionAmbiguous: issues.any(
        (issue) => issue != 'offer_kind_unproven',
      ) || kind == OfferKind.unknown,
      exclusiveProof: kind == OfferKind.exclusive,
    );

    return OfferParseResult(
      status: OfferParseStatus.parsed,
      offer: offer,
      issues: List.unmodifiable(issues),
    );
  }

  String? _extractCategory(List<String> lines, RidePlatform platform) {
    final normalized = lines.map((line) => line.toLowerCase()).join(' ');
    final categories = platform == RidePlatform.uber
        ? const [
            ('uberx', 'UberX'),
            ('uber x', 'UberX'),
            ('comfort', 'Comfort'),
            ('black', 'Black'),
            ('entrega', 'Entrega'),
          ]
        : const [
            ('99pop', '99Pop'),
            ('99 pop', '99Pop'),
            ('99plus', '99Plus'),
            ('99 plus', '99Plus'),
            ('comfort', 'Comfort'),
            ('black', 'Black'),
            ('entrega', 'Entrega'),
          ];
    for (final (needle, label) in categories) {
      if (normalized.contains(needle)) return label;
    }
    return null;
  }
}
