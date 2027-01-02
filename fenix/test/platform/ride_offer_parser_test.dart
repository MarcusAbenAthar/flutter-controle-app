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
    String? appearanceId,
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
    appearanceId: appearanceId ?? 'appearance-$captureId',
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
    expect(result.offer!.appearanceId, 'appearance-capture-uber-1');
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
    expect(result.offer!.extractionAmbiguous, isTrue);
    expect(result.issues, contains('category_ambiguous'));
  });

  test('does not let a distinct category override exact Comfort Exclusivo', () {
    final result = parser.parse(
      event(
        lines: const [
          'UberX',
          'Comfort Exclusivo',
          'R\$ 18,50',
          '4 min (1,2 km)',
          '12 min (6,0 km)',
        ],
      ),
    );

    expect(result.offer!.category, isNull);
    expect(result.offer!.extractionAmbiguous, isTrue);
    expect(result.issues, contains('category_ambiguous'));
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

  test(
    'ignores Uber wait supplement and keeps the exact fare and route legs',
    () {
      final result = parser.parse(
        event(
          lines: const [
            'Pgto. no app',
            'R\$13,90',
            'R\$1,91/km',
            'R\$1,02 por espera longa incl.',
            '2 min (0,648 km)',
            'Jardim Nova Europa, Campinas - SP',
            '13 min (6,6 km)',
            'Jardim Campos Eliseos, Campinas - SP',
            '1,7x',
          ],
        ),
      );

      expect(result.offer!.fare!.cents, 1390);
      expect(result.offer!.pickupDistanceMeters, 648);
      expect(result.offer!.tripDistanceMeters, 6600);
      expect(result.offer!.category, isNull);
      expect(result.offer!.extractionAmbiguous, isFalse);
    },
  );

  test(
    'keeps Comfort Exclusivo as the exact category with decimal point fare',
    () {
      final result = parser.parse(
        event(
          lines: const [
            'Comfort Exclusivo',
            'R\$ 8.63',
            'Est. de R\$2,78/km',
            '+15% de ganhos Uber Pro',
            '3 min (0.7 km)',
            'Jardim Amanda I, Hortolândia - SP',
            '6 minutos (2.4 km)',
            'Jardim Amanda II, Hortolândia - SP',
          ],
        ),
      );

      expect(result.offer!.fare!.cents, 863);
      expect(result.offer!.pickupDistanceMeters, 700);
      expect(result.offer!.tripDistanceMeters, 2400);
      expect(result.offer!.category, 'Comfort Exclusivo');
      expect(result.offer!.extractionAmbiguous, isFalse);
    },
  );

  test('ignores 99 dynamic base and stop fee, not the offered fare', () {
    final result = parser.parse(
      event(
        package: 'com.app99.driver',
        offerType: 'lista',
        lines: const [
          'R\$19,10',
          'R\$1,80/km',
          'R\$3,46 Tarifa base dinâmica incl.',
          'Taxa de parada de R\$0,70 inclusa',
          '9 min (2,7 km)',
          'Jardim Paranapanema, Campinas - SP',
          '1 parada(s)',
          '19 min (7,9 km)',
          'Vila Joaquim Inacio, Campinas - SP',
        ],
      ),
    );

    expect(result.offer!.fare!.cents, 1910);
    expect(result.offer!.pickupDistanceMeters, 2700);
    expect(result.offer!.tripDistanceMeters, 7900);
    expect(result.offer!.category, isNull);
    expect(result.offer!.extractionAmbiguous, isFalse);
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

  test('included or additional line does not drop a clean primary fare', () {
    for (final componentLine in const [
      'Componente incluso',
      'Componente adicional',
      'Adicional incluso R\$ 2,50',
      'Incluso',
      'Adicional R\$ 1,20',
    ]) {
      final result = parser.parse(
        event(
          lines: [
            'UberX',
            'R\$ 19,10',
            componentLine,
            '8 min (3,2 km)',
            '12 min (6,4 km)',
          ],
        ),
      );

      expect(result.offer!.fare?.cents, 1910);
      expect(result.issues, isNot(contains('fare_ambiguous')));
      expect(result.offer!.extractionAmbiguous, isFalse);
    }
  });

  test('calculator overlay cannot contaminate a Radar offer', () {
    final result = parser.parse(
      event(
        offerType: 'radar',
        lines: const [
          'UberX',
          'R\$ 19,10',
          '8 min (3,2 km)',
          '12 min (6,4 km)',
          '12',
          '×',
          '3',
          '=',
          '36',
        ],
      ),
    );

    expect(result.offer!.kind, OfferKind.radar);
    expect(result.offer!.fare, isNull);
    expect(result.offer!.pickupDurationSeconds, isNull);
    expect(result.offer!.pickupDistanceMeters, isNull);
    expect(result.issues, contains('calculator_overlay_ambiguous'));
    expect(result.offer!.extractionAmbiguous, isTrue);
  });

  test('calculator overlay does not drop a clean Radar card', () {
    final result = parser.parse(
      event(
        offerType: 'radar',
        lines: const [
          'Radar de viagens',
          'UberX',
          'R\$ 19,10',
          '+',
          '-',
          '2',
          '8',
          '8 min (3,2 km)',
          '12 min (6,4 km)',
        ],
      ),
    );

    expect(result.offer!.kind, OfferKind.radar);
    expect(result.offer!.fare?.cents, 1910);
    expect(result.offer!.tripDistanceMeters, 6400);
    expect(result.issues, isNot(contains('calculator_overlay_ambiguous')));
    expect(result.offer!.extractionAmbiguous, isFalse);
  });

  test('stops count is extracted from card lines', () {
    final oneStop = parser.parse(
      event(
        package: 'com.app99.driver',
        offerType: 'lista',
        lines: const [
          '99Pop',
          'R\$ 19,10',
          '9 min (2,7 km)',
          '1 parada(s)',
          '19 min (7,9 km)',
        ],
      ),
    );
    expect(oneStop.offer!.stopsCount, 1);

    final twoStops = parser.parse(
      event(
        lines: const [
          'UberX',
          'R\$ 25,00',
          'com 2 paradas',
          '4 min (1,2 km)',
          '15 min (8,0 km)',
        ],
      ),
    );
    expect(twoStops.offer!.stopsCount, 2);

    final noStops = parser.parse(event());
    expect(noStops.offer!.stopsCount, 0);
  });

  test('Negocia never selects the highest of multiple displayed amounts', () {
    final result = parser.parse(
      event(
        offerType: 'radar',
        lines: const [
          'Negocia',
          'UberX',
          'R\$ 19,10',
          'R\$ 22,00',
          '8 min (3,2 km)',
          '12 min (6,4 km)',
        ],
      ),
    );

    expect(result.offer!.fare, isNull);
    expect(result.issues, contains('negocia_fare_ambiguous'));
    expect(result.offer!.extractionAmbiguous, isTrue);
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

  test('capture and appearance identities must be distinct and canonical', () {
    expect(
      parser.parse(event(appearanceId: 'capture-uber-1')).status,
      OfferParseStatus.missingAppearanceIdentity,
    );
    expect(
      parser.parse(event(appearanceId: 'appearance with spaces')).status,
      OfferParseStatus.missingAppearanceIdentity,
    );
  });

  test('single distance leg promotes to trip only when R\$/km proves it', () {
    // Matches real fb13-uber-1390 OCR where pickup "2 min (648 m)" was omitted:
    // 13.90 / 1.91 = 7.28 km; gap over 6.6 km is 0.68 km (plausible short pickup).
    final proven = parser.parse(
      event(
        lines: const [
          'Pgto. no app',
          'R\$13,90 1,7x',
          'R\$1,91/km',
          '13 min (6.6 km)',
        ],
      ),
    );
    expect(proven.offer!.pickupDistanceMeters, isNull);
    expect(proven.offer!.tripDistanceMeters, 6600);
    expect(proven.offer!.pickupDurationSeconds, isNull);
    expect(proven.offer!.tripDurationSeconds, 780);

    // Pickup-only leg: 18.50 / 2.00 = 9.25 km; gap over 1.2 km is 8.05 km (> 4 km).
    final pickupOnly = parser.parse(
      event(
        lines: const ['UberX', 'R\$ 18,50', 'R\$ 2,00/km', '4 min (1,2 km)'],
      ),
    );
    expect(pickupOnly.offer!.pickupDistanceMeters, 1200);
    expect(pickupOnly.offer!.tripDistanceMeters, isNull);

    // Without R\$/km rate proof, never promote a lone leg.
    final noRate = parser.parse(
      event(lines: const ['UberX', 'R\$ 13,90', '13 min (6.6 km)']),
    );
    expect(noRate.offer!.pickupDistanceMeters, 6600);
    expect(noRate.offer!.tripDistanceMeters, isNull);
  });

  test('non-card identity cannot become an appearance', () {
    expect(
      parser.parse(event(identityOrigin: 'intencao-aceite')).status,
      OfferParseStatus.missingAppearanceIdentity,
    );
  });
}
