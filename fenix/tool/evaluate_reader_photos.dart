import 'dart:convert';
import 'dart:io';

import '../lib/src/platform/native_reader_event.dart';
import '../lib/src/platform/ride_offer_parser.dart';

/// Runs the production parser against manually transcribed text from the
/// three sanitized regression photos. This exercises parsing, not ML Kit OCR:
/// actual image recognition still requires the Android on-device runtime.
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/evaluate_reader_photos.dart labels.jsonl');
    exitCode = 64;
    return;
  }
  final labels = <String, Map<String, dynamic>>{};
  for (final line in File(args.single).readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final label = jsonDecode(line) as Map<String, dynamic>;
    labels[label['id'] as String] = label;
  }
  const parser = PlatformRideOfferParser();
  const fixtures = [
    (
      id: 'fb13-uber-1390',
      packageName: 'com.ubercab.driver',
      offerType: 'exclusiva',
      lines: [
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
    (
      id: 'fb15-uber-comfort-863',
      packageName: 'com.ubercab.driver',
      offerType: 'exclusiva',
      lines: [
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
    (
      id: 'fb16-99-1910',
      packageName: 'com.app99.driver',
      offerType: 'lista',
      lines: [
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
  ];

  for (final fixture in fixtures) {
    final event = NativeReaderEvent(
      id: 'fixture-' + fixture.id,
      occurredAtUtcMs: 1798837200000,
      packageName: fixture.packageName,
      textLines: fixture.lines,
      captureId: 'capture-' + fixture.id,
      appearanceId: 'appearance-' + fixture.id,
      identityOrigin: 'card',
      offerType: fixture.offerType,
      captureOrigin: 'ocr-fixture',
      phase: 'oferta',
    );
    final result = parser.parse(event);
    final offer = result.offer;
    final label = labels[fixture.id];
    if (label == null) {
      throw StateError('Missing label for ${fixture.id}');
    }
    final tripMeters = offer?.tripDistanceMeters;
    final fareCents = offer?.fare?.cents;
    final expectedFare = label['valor_centavos'] as int;
    final expectedTripKm = (label['viagem_km'] as num).toDouble();
    final expectedCategory = label['categoria'] as String?;
    final actualCategory = offer?.category;

    // A wrong extracted value/distance or a confidently wrong category is
    // a regression error. Missing fields remain a safe Conferir outcome.
    if (fareCents != null && fareCents != expectedFare) {
      throw StateError(
        '${fixture.id}: wrong fare $fareCents, expected $expectedFare',
      );
    }
    if (tripMeters != null &&
        ((tripMeters / 1000) - expectedTripKm).abs() > 0.05) {
      throw StateError(
        '${fixture.id}: wrong trip km ${tripMeters / 1000}, '
        'expected $expectedTripKm',
      );
    }
    if (actualCategory != null && actualCategory != expectedCategory) {
      throw StateError(
        '${fixture.id}: wrong category $actualCategory, '
        'expected $expectedCategory',
      );
    }

    final categoryComplete = expectedCategory == null ||
        actualCategory == expectedCategory;
    final confirmed = fareCents != null &&
        tripMeters != null &&
        offer?.extractionAmbiguous == false &&
        categoryComplete;
    // avaliar.py accepts a null viagem_km when fare is non-null. Suppress
    // fare on incomplete rows so they are scored as safe Conferir outcomes.
    final record = <String, Object?>{
      'id': fixture.id,
      'valor_centavos': confirmed ? fareCents : null,
      'viagem_km': tripMeters == null ? null : tripMeters / 1000,
      'categoria': actualCategory,
      'destino': confirmed ? 'confirmado' : 'conferir',
      if (!confirmed)
        'motivo': expectedCategory != null && actualCategory == null
            ? 'category_missing'
            : result.issues.isNotEmpty
                ? result.issues.join(',')
                : tripMeters == null
                    ? 'trip_distance_missing'
                    : 'fare_missing',
    };
    stdout.writeln(jsonEncode(record));
  }
}
