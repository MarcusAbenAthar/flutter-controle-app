import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v43 (rua 24/12 17:41–18:12, log + dump): o card da 99 mora
/// num container Flutter (broad_order_container) sem semântica
/// exposta — nenhum valor/km na árvore, nenhuma linha "card
/// capturado". "Cheguei" (17:50) não duplicou, mas o aceite
/// forte das 18:05 foi absorvido pela corrida das 17:42 ainda
/// aberta (sinais fracos 18:03, sem espera/fim): duas corridas
/// fundiram numa só.
void main() {
  const pacote99 = 'com.app99.driver';
  EventoLeitura ev(DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacote99, textos: textos);
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 24, hh, mm, ss);

  group('sequência real 17:42–18:05 (v43)', () {
    test('aceita → Cheguei → km → buraco → lista sem texto → aceita '
        'de novo: duas corridas separadas', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(h(17, 42, 41), ['Corrida aceita']),
        ev(h(17, 42, 42), ['Corrida aceita']), // toast duplicado
        ev(h(17, 50, 6), ['Cheguei']),
        ev(h(17, 52, 24), ['32 km/h', 'Gravando']),
        ev(h(17, 53, 14), ['28 km/h']),
        // Buraco 17:53:37→18:03:02 sem eventos.
        ev(h(18, 3, 2), ['30 km/h']),
        ev(h(18, 3, 52), ['25 km/h']),
        // Lista Flutter sem texto exposto (sinal estrutural).
        ev(h(18, 4, 47), ['Lista de corridas sem texto exposto']),
        ev(h(18, 5, 7), ['Corrida aceita']),
        ev(h(18, 5, 8), ['Corrida aceita']), // toast duplicado
        ev(h(18, 5, 21), ['20 km/h']),
      ]);
      expect(r.tocadas.length, 2);
      final primeira = r.tocadas[0];
      final segunda = r.tocadas[1];
      // Primeira fechou antes da segunda nascer, valor pendente
      // (card sem valor exposto, nada inventado).
      expect(primeira.status, 'pendente-valor');
      expect(primeira.valor, 0);
      expect(primeira.fimMs, greaterThan(primeira.inicioMs));
      expect(
          DateTime.fromMillisecondsSinceEpoch(primeira.fimMs)
              .isAfter(h(18, 5, 7)),
          isFalse);
      // Segunda nasceu separada, em andamento.
      expect(segunda.status, 'rascunho');
      expect(segunda.inicioMs,
          greaterThanOrEqualTo(h(18, 5, 7).millisecondsSinceEpoch));
      // Log mascarado mostra a lista vista sem valor exposto.
      expect(r.avisos.join('\n'), contains('card lista visto (99)'));
      expect(r.avisos.join('\n'), contains('sem valor exposto'));
    });

    test('Cheguei sozinho atualiza a aberta, não duplica nem fecha', () {
      final l = interpretarTela(pacote99, ['Cheguei']);
      expect(l!.embarque, isTrue);
      expect(l.aceiteForte, isFalse);
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(h(17, 42, 41), ['Corrida aceita']),
        ev(h(17, 50, 6), ['Cheguei']),
        ev(h(18, 5), ['Cheguei']), // embarque na mesma corrida não separa
      ]);
      expect(r.tocadas.length, 1);
      expect(r.tocadas.single.status, 'rascunho');
    });

    test('aceite forte encadeado sem card também separa', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(h(17, 42, 41), ['Corrida aceita']),
        ev(h(17, 50, 6), ['Cheguei']),
        ev(h(18, 3, 52), ['25 km/h']),
        ev(h(18, 5, 7), ['Corrida aceita']),
      ]);
      expect(r.tocadas.length, 2);
      expect(r.tocadas[0].status, 'pendente-valor');
      expect(r.avisos.join('\n'),
          contains('aceite novo fechou a anterior (99)'));
    });

    test('lista sem texto recusada/expirada não vira corrida', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(h(18, 4, 47), ['Lista de corridas sem texto exposto']),
        ev(h(18, 6), [
          'Preferências de solicitações',
          'Definir meu destino',
          'Status da solicitação',
        ]),
      ]);
      expect(r.tocadas, isEmpty);
      expect(r.cardsPendentes, isEmpty);
    });

    test('lista sem texto é card pendente sem valor inventado', () {
      final l = interpretarTela(
          pacote99, ['Lista de corridas sem texto exposto']);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.cardSemTexto, isTrue);
      expect(l.valor, 0);
    });
  });
}
