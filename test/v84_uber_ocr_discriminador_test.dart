import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// v84: regressao do descarte pos-OCR em ofertas Uber.
/// O OCR pode ler o preco e perder categoria/botao no recorte;
/// a fase+farejo da arvore ja validaram a oferta antes da captura.
void main() {
  final service = File(
    'android/app/src/main/kotlin/br/com/marcusaben/controle/'
    'CorridaAccessibilityService.java',
  ).readAsStringSync();

  test('oferta Uber pre-validada não exige segundo discriminador no OCR', () {
    expect(service, contains('ofertaUberPreValidada'));
    expect(
      service,
      contains('r.valor > 0 && !discriminador && !ofertaUberPreValidada'),
    );
    expect(
      service,
      contains('toLowerCase(Locale.ROOT).contains("uber")'),
    );
  });

  test('99 continua exigindo discriminador textual no OCR', () {
    expect(
      service,
      contains('r.valor > 0 && !discriminador && !ofertaUberPreValidada'),
    );
    expect(
      service,
      contains('99 continua exigindo discriminador textual no OCR'),
    );
  });

  test('OCR ainda precisa reconhecer valor positivo antes de enfileirar', () {
    expect(service, contains('if (r.valor > 0) {'));
    expect(service, contains('enfileirar(pacote, r.linhas, quando, captureId'));
    expect(service, contains('ocr-sem-discriminador-descartado'));
  });
}
