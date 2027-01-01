import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v44 (aprovado pelo Marcus 24/12 23h54): captura + OCR do
/// card quando a árvore vem sem valor (lista da 99 Flutter sem
/// semântica). Linhas simuladas = o que o OCR nativo entrega já
/// filtrado/mascarado, com o marcador 'Valor lido da tela'.
/// Árvore com valor não captura (gatilho nativo); aqui prova-se
/// o parser: plausibilidade, candidatos, recusada não registra,
/// aceite confirma marcado "lido da tela".
void main() {
  const pacote99 = 'com.app99.driver';
  EventoLeitura ev(DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacote99, textos: textos);
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 25, hh, mm, ss);

  // Card da lista como o OCR lê (exemplo real de reel, 24/12):
  // valor, R$/km, deslocamento em metros, viagem, botão.
  const cardOcr = [
    'Valor lido da tela',
    '99Pop',
    'R\$ 53,60',
    'R\$ 1,16/km',
    '3 min (504 m)',
    '69 min (45,7 km)',
    'Escolher',
  ];

  group('parser OCR do card (v44)', () {
    test('card lido da tela: valor/km/tempo, R\$/km não vira valor', () {
      final l = interpretarTela(pacote99, cardOcr);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.lidoDaTela, isTrue);
      expect(l.valor, 53.60);
      expect(l.kmIda, closeTo(0.504, 0.001));
      expect(l.kmDestino, 45.7);
      expect(l.tempoMin, 69);
      expect(l.valoresCandidatos, [53.60]);
    });

    test('erros clássicos de OCR: RS e ponto decimal', () {
      final l = interpretarTela(pacote99, [
        'Valor lido da tela',
        'RS 19.50',
        '14 min (6,4 km)',
        'Aceitar',
        'Recusar',
      ]);
      expect(l!.valor, 19.50);
      expect(l.kmIda + l.kmDestino, 6.4);
    });

    test('lista com 2 candidatos: provisório é o primeiro', () {
      final l = interpretarTela(pacote99, [
        'Valor lido da tela',
        'R\$ 18,90',
        '5 min (2,1 km)',
        '12 min (7,3 km)',
        'R\$ 32,40',
        '4 min (1,2 km)',
        '20 min (11,0 km)',
        'Escolher',
      ]);
      expect(l!.cardAmbiguo, isTrue);
      expect(l.valoresCandidatos, [18.90, 32.40]);
      expect(l.valor, 18.90);
    });

    test('plausibilidade rejeita dígito absurdo: valor pendente', () {
      // Vírgula perdida: R$ 1.950,00 numa corrida de 6 km.
      final l = interpretarTela(pacote99, [
        'Valor lido da tela',
        'R\$ 1.950,00',
        '14 min (6,4 km)',
        'Escolher',
      ]);
      expect(l, isNotNull);
      expect(l!.valor, 0);
      expect(l.valoresCandidatos, isEmpty);
      // R$/km impossível também cai.
      final l2 = interpretarTela(pacote99, [
        'Valor lido da tela',
        'R\$ 53,60',
        '2 min (0,5 km)',
        'Escolher',
      ]);
      expect(l2!.valor, 0);
    });

    test('OCR sem valor reconhecido: card pendente sem inventar', () {
      final l = interpretarTela(pacote99, ['Valor lido da tela', 'Escolher']);
      expect(l, isNotNull);
      expect(l!.valor, 0);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 0), ['Valor lido da tela', 'Escolher']),
        ],
      );
      expect(r.tocadas, isEmpty);
      expect(
        r.avisos.join('\n'),
        contains('card lista lido da tela (99): nenhum valor'),
      );
    });
  });

  group('fluxo card OCR → aceite (v44)', () {
    test('aceite confirma: nasce marcado lido da tela + contador', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 0), cardOcr),
          ev(h(8, 0, 20), ['Corrida aceita']),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.valor, 53.60);
      expect(c.valorDoCard, isTrue);
      expect(c.valorLidoDaTela, isTrue);
      expect(c.kmTotal, closeTo(46.204, 0.001));
      expect(r.valoresLidosDaTela, 1);
      expect(
        r.avisos.join('\n'),
        contains('card lista lido da tela (99): R\$ 53,60'),
      );
      expect(textoCorridaAnotada(c), contains('valor lido da tela'));
    });

    test('lista OCR ambígua nasce reajuste a confirmar', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 0), [
            'Valor lido da tela',
            'R\$ 18,90',
            '12 min (7,3 km)',
            'R\$ 32,40',
            '20 min (11,0 km)',
            'Escolher',
          ]),
          ev(h(8, 1), ['Corrida aceita']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 18.90);
      expect(c.reajusteAConfirmar, isTrue);
      expect(c.valorLidoDaTela, isTrue);
      expect(
        r.avisos.join('\n'),
        contains('card lista lido da tela (99): 2 candidatos'),
      );
    });

    test('card OCR recusado/expirado não vira corrida', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 0), cardOcr),
          ev(h(8, 2), [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ]),
        ],
      );
      expect(r.tocadas, isEmpty);
      expect(r.cardsPendentes, isEmpty);
      expect(r.valoresLidosDaTela, 0);
    });

    test('árvore com valor não marca lido da tela', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 0), [
            '2 corrida(s) nas opções de corridas',
            'Toque para selecionar uma',
            'R\$ 21,30',
            '10 min (5,0 km)',
          ]),
          ev(h(8, 1), ['Corrida aceita']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 21.30);
      expect(c.valorLidoDaTela, isFalse);
      expect(r.valoresLidosDaTela, 0);
    });

    test('tela final com valor confirma e desmarca lido da tela', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 0), cardOcr),
          ev(h(8, 1), ['Corrida aceita']),
          ev(h(9, 10), [
            'Detalhes da corrida',
            'Você ganhou R\$ 55,10',
            'Duração 1h9m',
          ]),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 55.10);
      expect(c.valorLidoDaTela, isFalse);
      expect(c.reajusteAConfirmar, isFalse);
    });
  });

  group('chave e contador (v44)', () {
    test('estado: chave desligada e contador lidos do mapa', () {
      final e = estadoLeitorDeMapa({
        'lerTelaLigado': false,
        'contValorTela': 7,
        'contValorCard': 9,
      });
      expect(e.lerTelaLigado, isFalse);
      expect(e.contValorTela, 7);
      final texto = textoContadores(e, h(10, 0));
      expect(texto, contains('Valor lido da tela: 7 corrida(s)'));
      expect(texto, contains('leitura pela tela desligada'));
    });

    test('padrão da chave é ligada', () {
      expect(estadoLeitorDeMapa(null).lerTelaLigado, isTrue);
      expect(const EstadoLeitor().lerTelaLigado, isTrue);
    });
  });
}
