import '../domain/brazilian_quantity_parser.dart';
import '../domain/money.dart';
import '../domain/money_parser.dart';
import '../domain/trip.dart';
import 'native_reader_event.dart';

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

    final captureId = event.captureId?.trim();
    final appearanceId = event.appearanceId?.trim();
    final validIdentity = RegExp(r'^[A-Za-z0-9_-]{1,128}$');
    if (captureId == null ||
        appearanceId == null ||
        !validIdentity.hasMatch(captureId) ||
        !validIdentity.hasMatch(appearanceId) ||
        captureId == appearanceId) {
      return const OfferParseResult(
        status: OfferParseStatus.missingAppearanceIdentity,
      );
    }

    final lines = event.textLines;
    final calculatorOverlay =
        event.offerType == 'radar' && _hasCalculatorOverlay(lines);
    final componentFareAmbiguous = _hasComponentFareQualifier(lines);
    final fareTokens = <String>[];
    for (final line in lines) {
      final matches = RegExp(
        r'R\s*\$\s*[0-9][0-9.,]*',
        caseSensitive: false,
      ).allMatches(line);
      for (final match in matches) {
        // Rates and separately itemized supplements are not the card fare.
        // Keep this defense in Dart even when native OCR filters already ran.
        if (_isRateSuffix(line.substring(match.end)) ||
            _isNonFareAmountLine(line)) {
          continue;
        }
        fareTokens.add(match.group(0)!);
      }
    }

    final parsedFares = fareTokens
        .map(_moneyParser.parse)
        .whereType<Money>()
        .toList(growable: false);
    final fareIsInRange =
        parsedFares.length == 1 &&
        parsedFares.single.cents >= 300 &&
        parsedFares.single.cents <= 60000;
    final fare = !calculatorOverlay &&
            !componentFareAmbiguous &&
            fareTokens.length == 1 &&
            fareIsInRange
        ? parsedFares.single
        : null;

    final durations = <int>[];
    final distances = <int>[];
    for (final line in calculatorOverlay ? const <String>[] : lines) {
      for (final match in RegExp(
        r'([0-9]+(?:[.,][0-9]+)?)\s*(?:min|minuto|minutos)\b',
        caseSensitive: false,
      ).allMatches(line)) {
        final scaled = _quantityParser.parseScaled(match.group(1)!, scale: 2);
        if (scaled != null) {
          durations.add((scaled * 60 / 100).round());
        }
      }
      for (final match in RegExp(
        r'([0-9]+(?:[.,][0-9]+)?)\s*km\b(?!\s*/\s*h\b)',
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
    final categoryResult = _extractCategory(lines, platform);
    final category = categoryResult.category;
    final localities = _extractLocalities(lines);
    final issues = <String>[];
    if (categoryResult.ambiguous) issues.add('category_ambiguous');
    if (calculatorOverlay) issues.add('calculator_overlay_ambiguous');
    if (componentFareAmbiguous) issues.add('fare_ambiguous');
    if (calculatorOverlay || componentFareAmbiguous) {
      // Fail closed: never let a component breakdown or calculator overlay
      // become the card's primary fare.
    } else if (fareTokens.isEmpty) {
      issues.add('fare_missing');
    } else if (fareTokens.length > 1) {
      issues.add('fare_ambiguous');
    } else if (parsedFares.isEmpty) {
      issues.add('fare_invalid');
    } else if (!fareIsInRange) {
      issues.add('fare_out_of_range');
    }
    if (durations.length > 2) issues.add('duration_ambiguous');
    if (distances.length > 2) issues.add('distance_ambiguous');
    if (kind == OfferKind.unknown) issues.add('offer_kind_unproven');

    final source = event.captureOrigin?.toLowerCase().contains('ocr') == true
        ? CaptureSource.onDeviceOcr
        : CaptureSource.accessibilityTree;

    final offer = OfferSnapshot(
      captureId: captureId,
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
      pickupLocality: localities.isNotEmpty ? localities.first : null,
      destinationLocality: localities.length > 1 ? localities[1] : null,
      extractionAmbiguous:
          issues.any((issue) => issue != 'offer_kind_unproven') ||
          kind == OfferKind.unknown,
      exclusiveProof: kind == OfferKind.exclusive,
    );

    return OfferParseResult(
      status: OfferParseStatus.parsed,
      offer: offer,
      issues: List.unmodifiable(issues),
    );
  }

  bool _hasComponentFareQualifier(List<String> lines) {
    return lines.any(
      (line) => RegExp(
        r'\\bcomponente\\s+(?:inclus[oa]s?|adicional(?:is)?)\\b',
        caseSensitive: false,
      ).hasMatch(line),
    );
  }

  bool _hasCalculatorOverlay(List<String> lines) {
    final normalized = lines.map((line) => line.trim()).toList();
    if (normalized.any(
      (line) => RegExp(
        r'^(?:calculadora|calculator)
    final normalized = suffix.trimLeft().toLowerCase();
    return RegExp(
      r'^(?:/\s*(?:km|min)\b|por\s+(?:km|min)\b)',
    ).hasMatch(normalized);
  }

  bool _isNonFareAmountLine(String line) {
    final normalized = line
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâã]'), 'a')
        .replaceAll(RegExp(r'[éê]'), 'e')
        .replaceAll(RegExp(r'[í]'), 'i')
        .replaceAll(RegExp(r'[óôõ]'), 'o')
        .replaceAll(RegExp(r'[ú]'), 'u')
        .replaceAll('ç', 'c');
    return RegExp(
      r'\b(?:espera|tarifa\s+base|taxa\s+de\s+parada)\b',
    ).hasMatch(normalized);
  }

  List<Locality> _extractLocalities(List<String> lines) {
    const validUfs = {
      'AC',
      'AL',
      'AP',
      'AM',
      'BA',
      'CE',
      'DF',
      'ES',
      'GO',
      'MA',
      'MT',
      'MS',
      'MG',
      'PA',
      'PB',
      'PR',
      'PE',
      'PI',
      'RJ',
      'RN',
      'RS',
      'RO',
      'RR',
      'SC',
      'SP',
      'SE',
      'TO',
    };
    final result = <Locality>[];
    final seen = <String>{};
    for (final rawLine in lines) {
      var line = rawLine.trim();
      line = line.replaceFirst(
        RegExp(
          r'^(embarque|coleta|destino|entrega|local)\s*:\s*',
          caseSensitive: false,
        ),
        '',
      );
      final match = RegExp(
        r'^(.{2,45}?),\s*(.{2,45}?)\s*[-/]\s*([A-Za-z]{2})$',
      ).firstMatch(line);
      if (match == null) continue;
      final neighborhood = match.group(1)!.trim();
      final municipality = match.group(2)!.trim();
      final stateCode = match.group(3)!.toUpperCase();
      if (!validUfs.contains(stateCode) ||
          !_isSafeLocalityPart(neighborhood, allowNumbers: true) ||
          !_isSafeLocalityPart(municipality)) {
        continue;
      }
      final key = '$neighborhood|$municipality|$stateCode'.toLowerCase();
      if (seen.add(key)) {
        result.add(
          Locality(
            neighborhood: neighborhood,
            municipality: municipality,
            stateCode: stateCode,
          ),
        );
      }
      if (result.length == 2) break;
    }
    return List.unmodifiable(result);
  }

  bool _isSafeLocalityPart(String value, {bool allowNumbers = false}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > 45 ||
        trimmed.split(RegExp(r'\s+')).length > 5 ||
        !RegExp(r'^[A-Za-zÀ-ÿ]').hasMatch(trimmed) ||
        RegExp(r'\d{3,}').hasMatch(trimmed)) {
      return false;
    }
    if (!allowNumbers && RegExp(r'\d').hasMatch(trimmed)) return false;
    final normalized = trimmed.toLowerCase();
    const forbidden = [
      'rua',
      'avenida',
      'rodovia',
      'estrada',
      'alameda',
      'travessa',
      'aceitar',
      'cancelar',
      'corrida',
      'viagem',
      'passageiro',
      'destino',
      'embarque',
      'coleta',
      'entrega',
      'ganhos',
      'tendencias',
      'spotify',
      'hoje',
      'amanha',
      'ontem',
      'agora',
    ];
    return !forbidden.any((word) => normalized.contains(word));
  }

  ({String? category, bool ambiguous}) _extractCategory(
    List<String> lines,
    RidePlatform platform,
  ) {
    // The compound label is valid only when both tokens occur together
    // on one line. Never combine a service name with a separate badge.
    final exactComfortExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])comfort\s+exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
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
    final found = <String>{};
    for (final (needle, label) in categories) {
      if (exactComfortExclusive && label == 'Comfort') continue;
      final pattern = RegExp(
        '(^|[^a-z0-9])${RegExp.escape(needle)}(?![a-z0-9])',
      );
      if (lines.any((line) => pattern.hasMatch(line.toLowerCase()))) {
        found.add(label);
      }
    }
    if (exactComfortExclusive) found.add('Comfort Exclusivo');

    final separateExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
    if (found.contains('Comfort') &&
        separateExclusive &&
        !exactComfortExclusive) {
      return (category: null, ambiguous: true);
    }
    if (found.length > 1) return (category: null, ambiguous: true);
    return (category: found.isEmpty ? null : found.single, ambiguous: false);
  }
}
,
        caseSensitive: false,
      ).hasMatch(line),
    )) {
      return true;
    }
    final controls = normalized.where(
      (line) => RegExp(r'^(?:[+\\-−×÷*/=]|AC|CE|DEL|C|⌫)
    final normalized = suffix.trimLeft().toLowerCase();
    return RegExp(
      r'^(?:/\s*(?:km|min)\b|por\s+(?:km|min)\b)',
    ).hasMatch(normalized);
  }

  bool _isNonFareAmountLine(String line) {
    final normalized = line
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâã]'), 'a')
        .replaceAll(RegExp(r'[éê]'), 'e')
        .replaceAll(RegExp(r'[í]'), 'i')
        .replaceAll(RegExp(r'[óôõ]'), 'o')
        .replaceAll(RegExp(r'[ú]'), 'u')
        .replaceAll('ç', 'c');
    return RegExp(
      r'\b(?:espera|tarifa\s+base|taxa\s+de\s+parada)\b',
    ).hasMatch(normalized);
  }

  List<Locality> _extractLocalities(List<String> lines) {
    const validUfs = {
      'AC',
      'AL',
      'AP',
      'AM',
      'BA',
      'CE',
      'DF',
      'ES',
      'GO',
      'MA',
      'MT',
      'MS',
      'MG',
      'PA',
      'PB',
      'PR',
      'PE',
      'PI',
      'RJ',
      'RN',
      'RS',
      'RO',
      'RR',
      'SC',
      'SP',
      'SE',
      'TO',
    };
    final result = <Locality>[];
    final seen = <String>{};
    for (final rawLine in lines) {
      var line = rawLine.trim();
      line = line.replaceFirst(
        RegExp(
          r'^(embarque|coleta|destino|entrega|local)\s*:\s*',
          caseSensitive: false,
        ),
        '',
      );
      final match = RegExp(
        r'^(.{2,45}?),\s*(.{2,45}?)\s*[-/]\s*([A-Za-z]{2})$',
      ).firstMatch(line);
      if (match == null) continue;
      final neighborhood = match.group(1)!.trim();
      final municipality = match.group(2)!.trim();
      final stateCode = match.group(3)!.toUpperCase();
      if (!validUfs.contains(stateCode) ||
          !_isSafeLocalityPart(neighborhood, allowNumbers: true) ||
          !_isSafeLocalityPart(municipality)) {
        continue;
      }
      final key = '$neighborhood|$municipality|$stateCode'.toLowerCase();
      if (seen.add(key)) {
        result.add(
          Locality(
            neighborhood: neighborhood,
            municipality: municipality,
            stateCode: stateCode,
          ),
        );
      }
      if (result.length == 2) break;
    }
    return List.unmodifiable(result);
  }

  bool _isSafeLocalityPart(String value, {bool allowNumbers = false}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > 45 ||
        trimmed.split(RegExp(r'\s+')).length > 5 ||
        !RegExp(r'^[A-Za-zÀ-ÿ]').hasMatch(trimmed) ||
        RegExp(r'\d{3,}').hasMatch(trimmed)) {
      return false;
    }
    if (!allowNumbers && RegExp(r'\d').hasMatch(trimmed)) return false;
    final normalized = trimmed.toLowerCase();
    const forbidden = [
      'rua',
      'avenida',
      'rodovia',
      'estrada',
      'alameda',
      'travessa',
      'aceitar',
      'cancelar',
      'corrida',
      'viagem',
      'passageiro',
      'destino',
      'embarque',
      'coleta',
      'entrega',
      'ganhos',
      'tendencias',
      'spotify',
      'hoje',
      'amanha',
      'ontem',
      'agora',
    ];
    return !forbidden.any((word) => normalized.contains(word));
  }

  ({String? category, bool ambiguous}) _extractCategory(
    List<String> lines,
    RidePlatform platform,
  ) {
    // The compound label is valid only when both tokens occur together
    // on one line. Never combine a service name with a separate badge.
    final exactComfortExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])comfort\s+exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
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
    final found = <String>{};
    for (final (needle, label) in categories) {
      if (exactComfortExclusive && label == 'Comfort') continue;
      final pattern = RegExp(
        '(^|[^a-z0-9])${RegExp.escape(needle)}(?![a-z0-9])',
      );
      if (lines.any((line) => pattern.hasMatch(line.toLowerCase()))) {
        found.add(label);
      }
    }
    if (exactComfortExclusive) found.add('Comfort Exclusivo');

    final separateExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
    if (found.contains('Comfort') &&
        separateExclusive &&
        !exactComfortExclusive) {
      return (category: null, ambiguous: true);
    }
    if (found.length > 1) return (category: null, ambiguous: true);
    return (category: found.isEmpty ? null : found.single, ambiguous: false);
  }
}
,
              caseSensitive: false)
          .hasMatch(line),
    ).length;
    final numericButtons = normalized.where(
      (line) => RegExp(r'^\\d+(?:[.,]\\d+)?
    final normalized = suffix.trimLeft().toLowerCase();
    return RegExp(
      r'^(?:/\s*(?:km|min)\b|por\s+(?:km|min)\b)',
    ).hasMatch(normalized);
  }

  bool _isNonFareAmountLine(String line) {
    final normalized = line
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâã]'), 'a')
        .replaceAll(RegExp(r'[éê]'), 'e')
        .replaceAll(RegExp(r'[í]'), 'i')
        .replaceAll(RegExp(r'[óôõ]'), 'o')
        .replaceAll(RegExp(r'[ú]'), 'u')
        .replaceAll('ç', 'c');
    return RegExp(
      r'\b(?:espera|tarifa\s+base|taxa\s+de\s+parada)\b',
    ).hasMatch(normalized);
  }

  List<Locality> _extractLocalities(List<String> lines) {
    const validUfs = {
      'AC',
      'AL',
      'AP',
      'AM',
      'BA',
      'CE',
      'DF',
      'ES',
      'GO',
      'MA',
      'MT',
      'MS',
      'MG',
      'PA',
      'PB',
      'PR',
      'PE',
      'PI',
      'RJ',
      'RN',
      'RS',
      'RO',
      'RR',
      'SC',
      'SP',
      'SE',
      'TO',
    };
    final result = <Locality>[];
    final seen = <String>{};
    for (final rawLine in lines) {
      var line = rawLine.trim();
      line = line.replaceFirst(
        RegExp(
          r'^(embarque|coleta|destino|entrega|local)\s*:\s*',
          caseSensitive: false,
        ),
        '',
      );
      final match = RegExp(
        r'^(.{2,45}?),\s*(.{2,45}?)\s*[-/]\s*([A-Za-z]{2})$',
      ).firstMatch(line);
      if (match == null) continue;
      final neighborhood = match.group(1)!.trim();
      final municipality = match.group(2)!.trim();
      final stateCode = match.group(3)!.toUpperCase();
      if (!validUfs.contains(stateCode) ||
          !_isSafeLocalityPart(neighborhood, allowNumbers: true) ||
          !_isSafeLocalityPart(municipality)) {
        continue;
      }
      final key = '$neighborhood|$municipality|$stateCode'.toLowerCase();
      if (seen.add(key)) {
        result.add(
          Locality(
            neighborhood: neighborhood,
            municipality: municipality,
            stateCode: stateCode,
          ),
        );
      }
      if (result.length == 2) break;
    }
    return List.unmodifiable(result);
  }

  bool _isSafeLocalityPart(String value, {bool allowNumbers = false}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > 45 ||
        trimmed.split(RegExp(r'\s+')).length > 5 ||
        !RegExp(r'^[A-Za-zÀ-ÿ]').hasMatch(trimmed) ||
        RegExp(r'\d{3,}').hasMatch(trimmed)) {
      return false;
    }
    if (!allowNumbers && RegExp(r'\d').hasMatch(trimmed)) return false;
    final normalized = trimmed.toLowerCase();
    const forbidden = [
      'rua',
      'avenida',
      'rodovia',
      'estrada',
      'alameda',
      'travessa',
      'aceitar',
      'cancelar',
      'corrida',
      'viagem',
      'passageiro',
      'destino',
      'embarque',
      'coleta',
      'entrega',
      'ganhos',
      'tendencias',
      'spotify',
      'hoje',
      'amanha',
      'ontem',
      'agora',
    ];
    return !forbidden.any((word) => normalized.contains(word));
  }

  ({String? category, bool ambiguous}) _extractCategory(
    List<String> lines,
    RidePlatform platform,
  ) {
    // The compound label is valid only when both tokens occur together
    // on one line. Never combine a service name with a separate badge.
    final exactComfortExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])comfort\s+exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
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
    final found = <String>{};
    for (final (needle, label) in categories) {
      if (exactComfortExclusive && label == 'Comfort') continue;
      final pattern = RegExp(
        '(^|[^a-z0-9])${RegExp.escape(needle)}(?![a-z0-9])',
      );
      if (lines.any((line) => pattern.hasMatch(line.toLowerCase()))) {
        found.add(label);
      }
    }
    if (exactComfortExclusive) found.add('Comfort Exclusivo');

    final separateExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
    if (found.contains('Comfort') &&
        separateExclusive &&
        !exactComfortExclusive) {
      return (category: null, ambiguous: true);
    }
    if (found.length > 1) return (category: null, ambiguous: true);
    return (category: found.isEmpty ? null : found.single, ambiguous: false);
  }
}
).hasMatch(line),
    ).length;
    return controls >= 2 && numericButtons >= 2;
  }

  bool _isRateSuffix(String suffix) {
    final normalized = suffix.trimLeft().toLowerCase();
    return RegExp(
      r'^(?:/\s*(?:km|min)\b|por\s+(?:km|min)\b)',
    ).hasMatch(normalized);
  }

  bool _isNonFareAmountLine(String line) {
    final normalized = line
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâã]'), 'a')
        .replaceAll(RegExp(r'[éê]'), 'e')
        .replaceAll(RegExp(r'[í]'), 'i')
        .replaceAll(RegExp(r'[óôõ]'), 'o')
        .replaceAll(RegExp(r'[ú]'), 'u')
        .replaceAll('ç', 'c');
    return RegExp(
      r'\b(?:espera|tarifa\s+base|taxa\s+de\s+parada)\b',
    ).hasMatch(normalized);
  }

  List<Locality> _extractLocalities(List<String> lines) {
    const validUfs = {
      'AC',
      'AL',
      'AP',
      'AM',
      'BA',
      'CE',
      'DF',
      'ES',
      'GO',
      'MA',
      'MT',
      'MS',
      'MG',
      'PA',
      'PB',
      'PR',
      'PE',
      'PI',
      'RJ',
      'RN',
      'RS',
      'RO',
      'RR',
      'SC',
      'SP',
      'SE',
      'TO',
    };
    final result = <Locality>[];
    final seen = <String>{};
    for (final rawLine in lines) {
      var line = rawLine.trim();
      line = line.replaceFirst(
        RegExp(
          r'^(embarque|coleta|destino|entrega|local)\s*:\s*',
          caseSensitive: false,
        ),
        '',
      );
      final match = RegExp(
        r'^(.{2,45}?),\s*(.{2,45}?)\s*[-/]\s*([A-Za-z]{2})$',
      ).firstMatch(line);
      if (match == null) continue;
      final neighborhood = match.group(1)!.trim();
      final municipality = match.group(2)!.trim();
      final stateCode = match.group(3)!.toUpperCase();
      if (!validUfs.contains(stateCode) ||
          !_isSafeLocalityPart(neighborhood, allowNumbers: true) ||
          !_isSafeLocalityPart(municipality)) {
        continue;
      }
      final key = '$neighborhood|$municipality|$stateCode'.toLowerCase();
      if (seen.add(key)) {
        result.add(
          Locality(
            neighborhood: neighborhood,
            municipality: municipality,
            stateCode: stateCode,
          ),
        );
      }
      if (result.length == 2) break;
    }
    return List.unmodifiable(result);
  }

  bool _isSafeLocalityPart(String value, {bool allowNumbers = false}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > 45 ||
        trimmed.split(RegExp(r'\s+')).length > 5 ||
        !RegExp(r'^[A-Za-zÀ-ÿ]').hasMatch(trimmed) ||
        RegExp(r'\d{3,}').hasMatch(trimmed)) {
      return false;
    }
    if (!allowNumbers && RegExp(r'\d').hasMatch(trimmed)) return false;
    final normalized = trimmed.toLowerCase();
    const forbidden = [
      'rua',
      'avenida',
      'rodovia',
      'estrada',
      'alameda',
      'travessa',
      'aceitar',
      'cancelar',
      'corrida',
      'viagem',
      'passageiro',
      'destino',
      'embarque',
      'coleta',
      'entrega',
      'ganhos',
      'tendencias',
      'spotify',
      'hoje',
      'amanha',
      'ontem',
      'agora',
    ];
    return !forbidden.any((word) => normalized.contains(word));
  }

  ({String? category, bool ambiguous}) _extractCategory(
    List<String> lines,
    RidePlatform platform,
  ) {
    // The compound label is valid only when both tokens occur together
    // on one line. Never combine a service name with a separate badge.
    final exactComfortExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])comfort\s+exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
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
    final found = <String>{};
    for (final (needle, label) in categories) {
      if (exactComfortExclusive && label == 'Comfort') continue;
      final pattern = RegExp(
        '(^|[^a-z0-9])${RegExp.escape(needle)}(?![a-z0-9])',
      );
      if (lines.any((line) => pattern.hasMatch(line.toLowerCase()))) {
        found.add(label);
      }
    }
    if (exactComfortExclusive) found.add('Comfort Exclusivo');

    final separateExclusive = lines.any(
      (line) => RegExp(
        r'(^|[^a-z0-9])exclusivo([^a-z0-9]|$)',
        caseSensitive: false,
      ).hasMatch(line.trim()),
    );
    if (found.contains('Comfort') &&
        separateExclusive &&
        !exactComfortExclusive) {
      return (category: null, ambiguous: true);
    }
    if (found.length > 1) return (category: null, ambiguous: true);
    return (category: found.isEmpty ? null : found.single, ambiguous: false);
  }
}
