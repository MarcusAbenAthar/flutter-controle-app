import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v42 (rua 24/12 15:57–16:19, log mascarado + dump): a lista
/// "opções de corridas" da 99 caía em [ignorada] (bloqueio v27
/// antes da detecção de card, no Java e no Dart), o pendente
/// nunca nascia e a corrida nascia só do toast "Corrida aceita",
/// sem valor/km/destino. E a espera das 16:19:57 podia sumir
/// entre drenarFila e limparFila (parser seguinte: 0).
void main() {
  const pacote99 = 'com.app99.driver';
  final t0 = DateTime(2026, 12, 24, 15, 57, 36);
  EventoLeitura ev(DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacote99, textos: textos);

  // Lista real: 2 corridas nas opções, toque pra selecionar.
  List<String> lista2() => [
    '2 corrida(s) nas opções de corridas',
    'Toque para selecionar uma',
    'R\$ 18,40',
    'R\$ 1,85/km',
    '3 min (1,2 km)',
    '22 min (9,9 km)',
    'R\$ 24,10',
    'R\$ 1,70/km',
    '5 min (2,0 km)',
    '30 min (14,2 km)',
  ];

  group('lista de opções 99 (v42)', () {
    test('lista não é ignorada: vira card pendente com candidatos', () {
      final l = interpretarTela(pacote99, lista2());
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valoresCandidatos, [18.40, 24.10]);
      expect(l.cardAmbiguo, isTrue);
      // Provisório é o primeiro da tela, não o maior.
      expect(l.valor, closeTo(18.40, 0.001));
    });

    test('sequência exata do log: lista → aceita → fraca → espera', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, lista2()),
          ev(t0.add(const Duration(seconds: 11)), ['Corrida aceita']),
          ev(t0.add(const Duration(minutes: 5)), [
            '32 km/h',
            'A gravação inicia automaticamente',
          ]),
          ev(t0.add(const Duration(minutes: 15)), ['28 km/h']),
          // Volta à espera 16:19:57 (22min21s depois da lista).
          ev(t0.add(const Duration(minutes: 22, seconds: 21)), [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ]),
        ],
      );
      final c = r.tocadas.single;
      // Nasceu do card (provisório), não só do toast.
      expect(c.valor, closeTo(18.40, 0.001));
      expect(c.valorDoCard, isTrue);
      // Ambíguo: marcado pra confirmar qual das duas foi.
      expect(c.reajusteAConfirmar, isTrue);
      // Espera fechou com fim e duração.
      expect(c.status, 'fechada');
      expect(c.fimMs, greaterThan(c.inicioMs));
      expect(c.duracao, isNotNull);
      expect(c.duracao!.inMinutes, inInclusiveRange(21, 23));
      // Log mascarado mostra captura e fechamento.
      expect(r.avisos.join('\n'), contains('card lista capturado (99)'));
      expect(r.avisos.join('\n'), contains('2 candidatos'));
      expect(r.avisos.join('\n'), contains('espera fechou corrida (99)'));
      expect(r.valoresDoCard, 1);
    });

    test('espera repetida depois de fechada: 0 atualizadas é correto', () {
      final r1 = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, ['Corrida aceita']),
          ev(t0.add(const Duration(minutes: 22)), [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ]),
        ],
      );
      final fechada = r1.tocadas.single;
      expect(fechada.status, 'pendente-valor');
      expect(fechada.fimMs, greaterThan(0));
      final r2 = processarEventosLeituraDetalhado(
        existentes: [fechada],
        eventos: [
          ev(t0.add(const Duration(minutes: 23)), [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ]),
        ],
      );
      expect(r2.tocadas, isEmpty);
    });

    test('lista com 1 corrida: card normal, sem marca de ambíguo', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, [
            '1 corrida(s) nas opções de corridas',
            'Toque para selecionar uma',
            'R\$ 18,40',
            '3 min (1,2 km)',
            '22 min (9,9 km)',
          ]),
          ev(t0.add(const Duration(seconds: 11)), ['Corrida aceita']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, closeTo(18.40, 0.001));
      expect(c.reajusteAConfirmar, isFalse);
      expect(
        r.avisos.join('\n'),
        contains('card lista capturado (99): R\$ 18,40'),
      );
    });

    test('lista sem valor/km não vira corrida nem pendente', () {
      final l = interpretarTela(pacote99, [
        '2 corrida(s) nas opções de corridas',
        'Toque para selecionar uma',
      ]);
      expect(l, isNull);
    });

    test('card pendente ambíguo sobrevive ao json (entre aberturas)', () {
      final card = CardPendente.deLeitura(
        interpretarTela(pacote99, lista2())!,
        t0,
      );
      final volta = CardPendente.fromJson(card.toJson());
      expect(volta.ambiguo, isTrue);
      expect(volta.valoresCandidatos, [18.40, 24.10]);
    });
  });
}
