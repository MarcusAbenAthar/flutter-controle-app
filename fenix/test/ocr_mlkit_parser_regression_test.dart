import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/platform/native_reader_event.dart';
import 'package:controle_fenix/src/platform/ride_offer_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final resultPath = Platform.environment['FENIX_OCR_RESULTS'];

  test(
    'production Dart parser matches labels from real ML Kit OCR',
    () {
      final resultsFile = File(resultPath!);
      final labels = File('test/fixtures/ocr-regression-labels.jsonl')
          .readAsLinesSync()
          .where((line) => line.trim().isNotEmpty)
          .map((line) => jsonDecode(line) as Map<String, dynamic>)
          .toList();

      final resultsById = <String, Map<String, dynamic>>{};
      final malformedLines = <String>[];
      if (resultsFile.existsSync()) {
        for (final line in resultsFile.readAsLinesSync().where(
          (line) => line.trim().isNotEmpty,
        )) {
          try {
            final result = jsonDecode(line) as Map<String, dynamic>;
            final id = result['id'] as String;
            if (resultsById.containsKey(id)) {
              malformedLines.add('duplicate OCR result id: $id');
            } else {
              resultsById[id] = result;
            }
          } catch (error) {
            malformedLines.add('invalid OCR JSONL row: $error');
          }
        }
      }

      const parser = PlatformRideOfferParser();
      final failures = <String>[...malformedLines];
      for (final label in labels) {
        final id = label['id'] as String;
        final result = resultsById[id];
        // ignore: avoid_print
        print('OCR_REGRESSION_BEGIN $id');
        if (result == null) {
          // ignore: avoid_print
          print('OCR_RAW_NOT_AVAILABLE');
          // ignore: avoid_print
          print('VERDICT=SEM_SAIDA_OCR');
          failures.add('$id: real OCR output missing');
          continue;
        }

        final raw = result['ocr_raw'] as String;
        final packageName = label['app'] == 'uber'
            ? 'com.ubercab.driver'
            : 'com.app99.driver';
        final event = NativeReaderEvent(
          id: 'ocr-regression-$id',
          occurredAtUtcMs: 1,
          packageName: packageName,
          textLines: raw.split(RegExp(r'\r?\n')),
          captureId: 'capture-$id',
          appearanceId: 'appearance-$id',
          identityOrigin: 'card',
          offerType: 'radar',
          captureOrigin: 'ocr_mlkit_regression',
          phase: 'oferta',
        );
        final parsed = parser.parse(event);
        final offer = parsed.offer;
        final expectedCents = label['valor_centavos'] as int;
        final expectedKm = (label['viagem_km'] as num).toDouble();
        final forbidden = (label['nao_e_valor_centavos'] as List<dynamic>)
            .cast<int>();

        final actualCents = offer?.fare?.cents;
        final actualKm = offer?.tripDistanceMeters == null
            ? null
            : offer!.tripDistanceMeters! / 1000.0;
        final expectedCategory = label['categoria'] as String?;
        final actualCategory = offer?.category;

        final divergences = <String>[];
        if (parsed.status != OfferParseStatus.parsed) {
          divergences.add('status=' + parsed.status.name);
        }
        if (actualCents == null) {
          divergences.add('valor principal não extraído');
        } else if (actualCents != expectedCents) {
          divergences.add(
            'valor: esperado $expectedCents centavos; obtido $actualCents',
          );
        }
        if (actualCents != null && forbidden.contains(actualCents)) {
          divergences.add('valor extraído pertence a nao_e_valor_centavos');
        }
        if (actualKm == null) {
          divergences.add('viagem_km não extraído');
        } else if ((actualKm - expectedKm).abs() > 0.05) {
          divergences.add(
            'viagem_km: esperado $expectedKm; obtido $actualKm; tolerância 0,05',
          );
        }
        if (actualCategory != expectedCategory) {
          divergences.add(
            'categoria: esperado $expectedCategory; obtido $actualCategory',
          );
        }

        // ignore: avoid_print
        print('OCR_RAW_BEGIN\n$raw\nOCR_RAW_END');
        // ignore: avoid_print
        print(
          'PARSER_RESULT status=' +
              parsed.status.name +
              ' cents=$actualCents '
                  'km=$actualKm category=$actualCategory issues=' +
              parsed.issues.toString(),
        );
        // ignore: avoid_print
        print(
          'LABEL_EXPECTED cents=$expectedCents km=$expectedKm '
          'category=$expectedCategory nao_e_valor=$forbidden',
        );
        // ignore: avoid_print
        print('DIVERGENCES=$divergences');
        // ignore: avoid_print
        print('VERDICT=' + (divergences.isEmpty ? 'APROVADO' : 'REPROVADO'));
        if (divergences.isNotEmpty) failures.add('$id: $divergences');
      }

      final unexpectedIds = resultsById.keys
          .where((id) => !labels.any((label) => label['id'] == id))
          .toList();
      if (unexpectedIds.isNotEmpty) {
        failures.add('unexpected OCR result ids: $unexpectedIds');
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    },
    skip: resultPath == null
        ? 'Requires real ML Kit output from the Android instrumentation job.'
        : false,
  );
}
