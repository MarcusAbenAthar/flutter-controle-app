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

  test('non-card identity cannot become an appearance', () {
    expect(
      parser.parse(event(identityOrigin: 'intencao-aceite')).status,
      OfferParseStatus.missingAppearanceIdentity,
    );
  });
}
