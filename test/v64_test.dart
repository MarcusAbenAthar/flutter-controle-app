import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v64: feedback 26/12 10:47 + dump 10:30–10:46.
/// Total do dia (25,61 = 12,22 + 13,39) ocupou o lugar do
/// valor da última viagem em 1 s; km contaminado; contador
/// divergente; OCR de overlay alheio; OCR exclusiva 99 sem
/// casar; leitura próxima 13,26 × 13,39. Marcus 10:51:
/// oferta chega com Uber/99 em segundo plano (overlay sobre
/// outro app) — candidato da notificação/overlay sem ler o
/// app de baixo.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t, [String p = uber]) =>
      EventoLeitura(quando: q, pacote: p, textos: t);

  Corrida pendente({
    String id = 'auto-x',
    String origem = 'Uber',
    String categoria = 'UberX',
    double valor = 0,
    bool valorDoCard = false,
    DateTime? inicio,
    DateTime? fim,
  }) => Corrida(
    data: '2026-12-26',
    hora: '08:07',
    valor: valor,
    origem: origem,
    categoria: categoria,
    id: id,
    automatica: true,
    status: valor > 0 ? 'fechada' : 'pendente-valor',
    inicioMs: (inicio ?? h(8, 7)).millisecondsSinceEpoch,
    fimMs: (fim ?? h(8, 23)).millisecondsSinceEpoch,
    atualizadaMs: (fim ?? h(8, 23)).millisecondsSinceEpoch,
    valorDoCard: valorDoCard,
  );

  group('total do dia não vira valor de corrida (v64)', () {
    // Layout do dump: rótulo longe do valor (13 linhas).
    final telaUltima = [
      'ÚLTIMA VIAGEM',
      'Hoje às 8:04',
      'VER HISTÓRICO DE GANHOS',
      'Mais 10% em Ganhos',
      'Procurando viagens',
      'R\$ 12,22',
    ];
    final telaTotal = [
      'ÚLTIMA VIAGEM',
      'Hoje às 8:04',
      'VER HISTÓRICO DE GANHOS',
      'Mais 10% em Ganhos',
      'Procurando viagens',
      'R\$ 25,61',
    ];

    test('seção última viagem alcança o valor longe do rótulo', () {
      final l = interpretarTela(uber, telaUltima);
      expect(l?.valor, 12.22);
    });

    test('seção de ganhos rejeita o total', () {
      final l = interpretarTela(uber, [
        'Seus ganhos',
        'Ganhos de hoje',
        'R\$ 25,61',
      ]);
      expect(l?.valor ?? 0, 0);
    });

    test('sequência dump: 12,22 aplica, 25,61 não sobrescreve', () {
      final r = processarEventosLeituraDetalhado(
        existentes: [pendente()],
        eventos: [
          ev(h(10, 30, 29), telaUltima),
          ev(h(10, 30, 30), telaTotal),
        ],
      );
      expect(r.tocadas.single.valor, 12.22);
      expect(r.avisos.any((a) => a.contains('aplicado') || a.contains('revisitado')), isTrue);
    });

    test('divergência grande card × final não aplica', () {
      final r = processarEventosLeituraDetalhado(
        existentes: [
          pendente(
            categoria: 'Comfort',
            valor: 13.39,
            valorDoCard: true,
            inicio: h(9, 44),
            fim: h(9, 53),
          ),
        ],
        eventos: [
          ev(h(10, 0), ['Última viagem de Comfort', 'R\$ 25,61']),
        ],
      );
      expect(r.tocadas.single.valor, 13.39);
      expect(r.tocadas.single.reajusteAConfirmar, isTrue);
    });

    test('última viagem UberX não fecha pendente Comfort', () {
      final r = processarEventosLeituraDetalhado(
        existentes: [pendente(categoria: 'Comfort')],
        eventos: [
          ev(h(10, 30), ['Última viagem de Uber X', 'R\$ 12,22']),
        ],
      );
      expect(r.tocadas, isEmpty);
    });
  });

  group('km contaminado (v64)', () {
    test('103,5 km/9 min: km cai, valor fica', () {
      final l = interpretarTela(app99, [
        'Valor lido da tela',
        'R\$54,89',
        'R\$2,20 por km',
        '5Min (2,5km)',
        '9Min (101,0km)',
      ]);
      expect(l?.valor, 54.89);
      expect((l?.kmIda ?? 0) + (l?.kmDestino ?? 0), 0);
    });

    test('3,6 km/6 min do dump é plausível e fica', () {
      final l = interpretarTela(uber, [
        'Destino de [nome]',
        '6 min',
        '3,6 km',
        'Comfort',
      ]);
      expect(l?.kmDestino, 3.6);
    });
  });

  group('casamento OCR exclusiva 99 (v64)', () {
    test('aceite com resíduo do card casa, contador reflete', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(9, 0), [
            'Valor lido da tela',
            'R\$18,50',
            'R\$2,20 por km',
            '5Min (2,5km)',
            '22Min (8,4km)',
          ], app99),
          ev(h(9, 0, 20), [
            'Corrida aceita',
            'R\$18,50',
            'R\$2,20 por km',
            '5Min (2,5km)',
          ], app99),
        ],
      );
      expect(r.tocadas.single.valor, 18.50);
      expect(r.valoresDoCard, 1);
      expect(r.valoresLidosDaTela, 1);
    });

    test('OCR atrasado sem identidade não casa retroativo (reauditoria)', () {
      // Aceite sem categoria/destino e OCR sem categoria/
      // destino/captura vinculada: único sem vínculo é
      // recusado, valor fica pendente editável. Com vínculo
      // de captura ou identidade, casa (matriz reauditoria).
      final aceite = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(9, 0, 20), ['Corrida aceita'], app99),
        ],
      );
      final r = processarEventosLeituraDetalhado(
        existentes: aceite.tocadas,
        eventos: [
          ev(h(9, 0), [
            'Valor lido da tela',
            'R\$18,50',
            'R\$2,20 por km',
            '5Min (2,5km)',
            '22Min (8,4km)',
          ], app99),
        ],
      );
      expect(r.tocadas, isEmpty);
      expect(r.valoresDoCard, 0);
      expect(r.valoresLidosDaTela, 0);
      expect(aceite.tocadas.single.valor, 0);
      expect(aceite.tocadas.single.valorConfirmado, 0);
    });
  });

  group('overlay sobre outro app (Marcus 10:51)', () {
    test('candidato da notificação/overlay sem ler o app de baixo', () {
      // Eventos que chegam são só do pacote alvo (janela
      // overlay/notificação); texto do app em primeiro plano
      // nunca entra como evento do alvo. Sequência: oferta
      // em segundo plano, aceite ao abrir o app.
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(10, 51), [
            'Nova solicitação',
            'UberX',
            'R\$ 21,40',
            'R\$2,14/km aprox.',
            '4 min (1.8 km)',
            '14 minutos (10.0 km)',
            'Aceitar',
          ]),
          ev(h(10, 52), ['Aguardando usuário', 'UberX']),
        ],
      );
      expect(r.tocadas.single.valor, 21.40);
      expect(r.valoresDoCard, 1);
    });

    test('valor solto sem discriminador não vira candidato', () {
      final l = interpretarTela(app99, [
        'Valor lido da tela',
        'R\$ 42,00',
      ]);
      // Sem tempo/km/categoria/botão: evidência insuficiente.
      expect(l, isNull);
    });
  });

  group('divergência pequena (v64)', () {
    test('13,26 × 13,39: final vence sem desconfiança', () {
      final r = processarEventosLeituraDetalhado(
        existentes: [
          pendente(
            categoria: 'Comfort',
            valor: 13.26,
            valorDoCard: true,
            inicio: h(6, 54),
            fim: h(7, 9),
          ).copiarCom(kmDestino: 5.0),
        ],
        eventos: [
          ev(h(7, 10), ['Última viagem de Comfort', 'R\$ 13,39']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 13.39);
      expect(c.reajusteAConfirmar, isFalse);
      expect(c.valorConfirmado, 13.39);
      expect(
        r.divergencias.any((d) => d.contains('13,26')),
        isTrue,
      );
    });
  });
}
