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
      event(lines: const ['UberX', 'R\$ 18,50', '4 min (1,2 km)', 'Exclusivo']),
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
      event(captureId: 'capture-2', occurredAtUtcMs: 1798837300000),
    );

    expect(first.status, OfferReadStatus.ready);
    expect(second.status, OfferReadStatus.ready);
    expect(
      first.offer!.structuralFingerprint,
      second.offer!.structuralFingerprint,
    );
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
      final matches = RegExp(
        r'R\s*\$\s*[0-9][0-9.,]*',
        caseSensitive: false,
      ).allMatches(line);
      for (final match in matches) {
        // R$/km and R$/min are rates, not the offered trip fare.
        // The Dart parser defends this contract independently of native filters.
        if (_isRateSuffix(line.substring(match.end))) continue;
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
    final fare = fareTokens.length == 1 && fareIsInRange
        ? parsedFares.single
        : null;

    final durations = <int>[];
    final distances = <int>[];
    for (final line in lines) {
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
    final category = _extractCategory(lines, platform);
    final localities = _extractLocalities(lines);
    final issues = <String>[];
    if (fareTokens.isEmpty) {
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

  bool _isRateSuffix(String suffix) {
    final normalized = suffix.trimLeft().toLowerCase();
    return RegExp(
      r'^(?:/\s*(?:km|min)\b|por\s+(?:km|min)\b)',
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
    final found = <String>{};
    for (final (needle, label) in categories) {
      final pattern = RegExp(
        '(^|[^a-z0-9])${RegExp.escape(needle)}([^a-z0-9]|\$)',
      );
      if (pattern.hasMatch(normalized)) found.add(label);
    }
    return found.length == 1 ? found.single : null;
  }
}
import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/domain/trip.dart';
import 'package:controle_fenix/src/platform/native_reader_gateway.dart';
import 'package:controle_fenix/src/platform/ride_offer_parser.dart';

void main() {
  const parser = PlatformRideOfferParser();

  NativeReaderEvent event({
    String package = 'com.ubercab.driver',
    String phase = 'oferta',
    String offerType = 'exclusiva',
    String captureId = 'capture-uber-1',
    String identityOrigin = 'card',
    String captureOrigin = 'arvore',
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
    id: 'event-1',
    occurredAtUtcMs: 1798837200000,
    packageName: package,
    textLines: lines,
    captureId: captureId,
    identityOrigin: identityOrigin,
    offerType: offerType,
    captureOrigin: captureOrigin,
    phase: phase,
  );

  test('parses a complete Uber offer without conflating identities', () {
    final result = parser.parse(event());

    expect(result.status, OfferParseStatus.parsed);
    expect(result.offer, isNotNull);
    expect(result.offer!.platform, RidePlatform.uber);
    expect(result.offer!.captureId, 'capture-uber-1');
    expect(result.offer!.appearanceId, 'capture-uber-1');
    expect(result.offer!.kind, OfferKind.exclusive);
    expect(result.offer!.exclusiveProof, isTrue);
    expect(result.offer!.fare!.cents, 1850);
    expect(result.offer!.pickupDurationSeconds, 240);
    expect(result.offer!.pickupDistanceMeters, 1200);
    expect(result.offer!.tripDurationSeconds, 720);
    expect(result.offer!.tripDistanceMeters, 6000);
    expect(result.offer!.category, 'UberX');
    expect(result.offer!.pickupLocality?.neighborhood, 'Centro');
    expect(result.offer!.pickupLocality?.municipality, 'Campinas');
    expect(result.offer!.pickupLocality?.stateCode, 'SP');
    expect(result.offer!.destinationLocality?.neighborhood, 'Cambuí');
    expect(result.offer!.destinationLocality?.municipality, 'Campinas');
    expect(result.offer!.destinationLocality?.stateCode, 'SP');
    expect(result.offer!.hasPlausibleIdentity, isTrue);
    expect(result.offer!.extractionAmbiguous, isFalse);
  });

  test('parses 99 card fields but rejects multiple fares as ambiguous', () {
    final result = parser.parse(
      event(
        package: 'com.app99.driver',
        offerType: 'lista',
        lines: const [
          'Opções de corridas',
          '99Pop',
          'R\$ 14,00',
          'R\$ 18,00',
          '3 min (1,0 km)',
          '15 min (8,0 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Escolher',
        ],
      ),
    );

    expect(result.status, OfferParseStatus.parsed);
    expect(result.offer!.platform, RidePlatform.ninetyNine);
    expect(result.offer!.kind, OfferKind.list);
    expect(result.offer!.category, '99Pop');
    expect(result.offer!.fare, isNull);
    expect(result.offer!.extractionAmbiguous, isTrue);
    expect(result.issues, contains('fare_ambiguous'));
    expect(result.offer!.hasPlausibleIdentity, isFalse);
  });

  test('does not guess when multiple service categories are present', () {
    final result = parser.parse(
      event(
        lines: const [
          'UberX',
          'Comfort',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );

    expect(result.offer!.category, isNull);
  });

  test('radar offer keeps pickup metrics without inventing trip metrics', () {
    final result = parser.parse(
      event(
        offerType: 'radar',
        lines: const [
          'Radar de viagens',
          'UberX',
          'R\$ 16,40',
          '9 min (5,2 km)',
          'Selecionar',
        ],
      ),
    );

    expect(result.offer!.kind, OfferKind.radar);
    expect(result.offer!.pickupDistanceMeters, 5200);
    expect(result.offer!.tripDistanceMeters, isNull);
    expect(result.offer!.hasPlausibleIdentity, isFalse);
  });

  test('rejects street addresses and temporal labels as localities', () {
    final result = parser.parse(
      event(
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Rua das Flores, 123 - Centro, Campinas - SP',
          'Hoje, Campinas - SP',
          'Exclusivo',
        ],
      ),
    );

    expect(result.offer!.pickupLocality, isNull);
    expect(result.offer!.destinationLocality, isNull);
  });

  test('rejects fares outside native card limits', () {
    final belowMinimum = parser.parse(
      event(
        lines: const [
          'UberX',
          'R\$ 2,99',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );
    final aboveMaximum = parser.parse(
      event(
        lines: const [
          'UberX',
          'R\$ 600,01',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );

    expect(belowMinimum.offer!.fare, isNull);
    expect(belowMinimum.issues, contains('fare_out_of_range'));
    expect(aboveMaximum.offer!.fare, isNull);
    expect(aboveMaximum.issues, contains('fare_out_of_range'));
  });

  test('does not count R\$/km as the offered fare', () {
    final result = parser.parse(
      event(
        lines: const [
          'UberX',
          'R\$ 1,83/km',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          'Exclusivo',
        ],
      ),
    );

    expect(result.status, OfferParseStatus.parsed);
    expect(result.offer!.fare, isNull);
    expect(result.issues, contains('fare_missing'));
    expect(result.offer!.hasPlausibleIdentity, isFalse);
  });

  test('does not interpret speed in km/h as a trip distance', () {
    final result = parser.parse(
      event(
        lines: const [
          'UberX',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
          '30 km/h',
          'Exclusivo',
        ],
      ),
    );

    expect(result.offer!.pickupDistanceMeters, 1200);
    expect(result.offer!.tripDistanceMeters, 6000);
    expect(result.issues, isNot(contains('distance_ambiguous')));
  });

  test('OCR source is recorded without retaining image content', () {
    final result = parser.parse(event(captureOrigin: 'ocr'));
    expect(result.offer!.source, CaptureSource.onDeviceOcr);
  });

  test('non-offer phase is ignored', () {
    expect(
      parser.parse(event(phase: 'aceita')).status,
      OfferParseStatus.notOffer,
    );
  });

  test('unknown package is rejected', () {
    expect(
      parser.parse(event(package: 'com.example.other')).status,
      OfferParseStatus.unsupportedPlatform,
    );
  });

  test('non-card identity cannot become an appearance', () {
    expect(
      parser.parse(event(identityOrigin: 'intencao-aceite')).status,
      OfferParseStatus.missingAppearanceIdentity,
    );
  });
}
