import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Reauditoria v90 (30/12 noite): furos que a primeira
/// correção declarou fechados e não estavam. Entrada bruta
/// (List<String> de tela) sempre que o pipeline é o alvo;
/// volume/tombstone usam a fila direto, nomeado no teste.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  final t0 = DateTime(2026, 12, 30, 12);

  DateTime em(int segundos) => t0.add(Duration(seconds: segundos));

  EventoLeitura ev(
    String pacote,
    int segundos,
    List<String> textos, {
    String captureId = '',
  }) => EventoLeitura(
    quando: em(segundos),
    pacote: pacote,
    textos: textos,
    captureId: captureId,
  );

  ResultadoProcessamento rodar(
    List<EventoLeitura> eventos, {
    List<Corrida> existentes = const [],
    Map<String, CardPendente> cards = const {},
    List<TombstoneDecisao> tombstones = const [],
  }) => processarEventosLeituraDetalhado(
    existentes: existentes,
    eventos: eventos,
    cardsPendentes: cards,
    tombstonesIniciais: tombstones,
  );

  List<String> cardUber({
    String categoria = 'UberX',
    String valor = '18,50',
    String destino = 'Cambuí, Campinas - SP',
    List<String> extras = const [],
    List<String> botoes = const ['Aceitar'],
  }) => [
    if (categoria.isNotEmpty) categoria,
    'R\$ $valor',
    '4 min (1,2 km)',
    '12 min (6,0 km)',
    'Centro, Campinas - SP',
    destino,
    ...extras,
    ...botoes,
  ];

  List<String> aceite([List<String> extras = const []]) => [
    'Corrida aceita',
    ...extras,
  ];

  List<String> andamento() => [
    'A caminho do destino',
    'Destino de [nome]',
    '8 min',
    '4,0 km',
  ];

  List<String> agendada({
    String horario = 'Amanhã 6:40',
    String valor = '120,00',
    String destino = 'Cambuí, Campinas - SP',
  }) => [
    'Solicitação de reserva',
    'Uber Reserve: Comfort',
    horario,
    '48 min (46,5 km)',
    'Destino: $destino',
    'Aceitar • R\$ $valor',
  ];

  bool temFalha(ResultadoProcessamento r, String motivo) =>
      r.falhas.any((f) => f.motivo == motivo);

  group('4 andamento: alvo null nunca confirma, alvo só identidade', () {
    test('andamento sem alvo não confirma card (pendente sem valor)', () {
      final r = rodar([ev(uber, 0, cardUber()), ev(uber, 60, andamento())]);
      // Corrida anotada pendente, fora do bruto; valor do card
      // não é confirmado pelo andamento e o retrato continua.
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorDoCard, isFalse);
      expect(r.tocadas.single.valorConfirmado, 0);
      expect(r.cardsPendentes.values.single.valor, 18.50);
    });

    test('andamento forte sozinho anota pendente sem valor', () {
      final r = rodar([ev(uber, 0, andamento())]);
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.status, 'rascunho');
      expect(r.tocadas.single.valorConfirmado, 0);
    });

    test('andamento com identidade do alvo aplica sem fechar', () {
      final lote1 = rodar([ev(uber, 0, cardUber()), ev(uber, 20, aceite())]);
      final alvo = lote1.tocadas.single;
      // Nova idêntica aos 120 s vira pendente; andamento dela
      // tem identidade com o alvo (valor+categoria+destino).
      final lote2 = rodar(
        [
          ev(uber, 120, cardUber()),
          ev(uber, 180, [
            'A caminho do destino',
            'Destino de [nome]',
            '12 min',
            '6,0 km',
            'UberX',
            'Centro, Campinas - SP',
            'Cambuí, Campinas - SP',
          ]),
        ],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas.map((c) => c.id).toSet(), {alvo.id});
      expect(lote2.tocadas.single.status, 'rascunho');
      expect(lote2.tocadas.single.valor, 18.50);
      expect(lote2.cardsPendentes, isEmpty);
    });

    test('andamento de alvo diferente não confirma card novo', () {
      final lote1 = rodar([ev(uber, 0, cardUber()), ev(uber, 20, aceite())]);
      final lote2 = rodar([
        ev(
          uber,
          300,
          cardUber(valor: '35,00', destino: 'Barão Geraldo, Campinas - SP'),
        ),
        ev(uber, 360, andamento()),
      ], existentes: lote1.tocadas);
      // Sem identidade: não associa ao único aberto.
      expect(lote2.tocadas, isEmpty);
      expect(temFalha(lote2, 'andamento-sem-identidade'), isTrue);
      expect(lote2.cardsPendentes.values.single.valor, 35.00);
    });
  });

  group('1 retroativo exige identidade', () {
    test('único sem vínculo é recusado, tempo não inicia 100', () {
      final lote1 = rodar([ev(uber, 0, aceite())]);
      expect(lote1.tocadas.single.categoria, isEmpty);
      final lote2 = rodar([
        ev(uber, 30, ['Valor lido da tela', ...cardUber(categoria: '')]),
      ], existentes: lote1.tocadas);
      expect(lote2.tocadas, isEmpty);
      expect(lote2.cardsPendentes, isEmpty);
      expect(lote2.valoresDoCard, 0);
      expect(temFalha(lote2, 'retroativo-ambiguo'), isTrue);
      expect(lote2.tombstones.any((t) => t.decisao == 'ambiguo'), isTrue);
    });

    test('categoria igual mas desconhecida e longe não basta', () {
      final lote1 = rodar([
        ev(uber, 540, aceite(['UberX'])),
      ]);
      final lote2 = rodar([
        ev(uber, 0, cardUber(botoes: const [])),
      ], existentes: lote1.tocadas);
      expect(lote2.tocadas, isEmpty);
      expect(lote2.valoresDoCard, 0);
      expect(temFalha(lote2, 'retroativo-ambiguo'), isTrue);
    });

    test('categoria sozinha perto NÃO aplica (item 1)', () {
      final lote1 = rodar([
        ev(uber, 0, aceite(['UberX'])),
      ]);
      final lote2 = rodar([
        ev(uber, 30, ['Valor lido da tela', ...cardUber()]),
      ], existentes: lote1.tocadas);
      expect(lote2.tocadas, isEmpty);
      expect(lote2.valoresDoCard, 0);
      expect(temFalha(lote2, 'retroativo-ambiguo'), isTrue);
    });

    test('categoria + destino + embarque aplica (legítimo)', () {
      final lote1 = rodar([
        ev(
          uber,
          0,
          aceite(['UberX', 'Centro, Campinas - SP', 'Cambuí, Campinas - SP']),
        ),
      ]);
      final lote2 = rodar([
        ev(uber, 30, ['Valor lido da tela', ...cardUber()]),
      ], existentes: lote1.tocadas);
      expect(lote2.tocadas.single.valor, 18.50);
      expect(lote2.valoresDoCard, 1);
    });
  });

  group('9 agendadas pelo motor único, sem primeiro', () {
    test('aceite casa a segunda pelo horário, não a primeira', () {
      final r = rodar([
        ev(uber, 0, agendada()),
        ev(
          uber,
          60,
          agendada(
            horario: 'Amanhã 7:10',
            valor: '150,00',
            destino: 'Barão Geraldo, Campinas - SP',
          ),
        ),
        ev(uber, 120, const ['Reserva aceita', 'Amanhã 7:10']),
      ]);
      final compromisso = r.tocadas.single;
      expect(compromisso.status, 'agendada');
      expect(compromisso.valor, 150.00);
      expect(compromisso.bairroDestino, 'Barão Geraldo');
      expect(compromisso.valorConfirmado, 0);
    });

    test('aceite sem identidade não herda card nenhum', () {
      final r = rodar([
        ev(uber, 0, agendada()),
        ev(uber, 60, const ['Reserva aceita']),
      ]);
      final compromisso = r.tocadas.single;
      expect(compromisso.status, 'agendada');
      expect(compromisso.valor, 0);
      expect(r.cardsPendentes, hasLength(1));
      expect(temFalha(r, 'agendada-ambigua'), isTrue);
    });

    test('promoção: identidade de destino separa duas na janela', () {
      final lote1 = rodar([
        ev(uber, 0, agendada()),
        ev(uber, 30, const ['Reserva aceita', 'Amanhã 6:40']),
        ev(
          uber,
          60,
          agendada(
            horario: 'Amanhã 7:10',
            valor: '150,00',
            destino: 'Barão Geraldo, Campinas - SP',
          ),
        ),
        ev(uber, 90, const ['Reserva aceita', 'Amanhã 7:10']),
      ]);
      expect(lote1.tocadas, hasLength(2));
      // Amanhã 06:55 = t0 + 18h55, equidistante das duas.
      final lote2 = rodar([
        ev(uber, 68100, const [
          'Encontro com [nome]',
          'Destino: Barão Geraldo, Campinas - SP',
        ]),
      ], existentes: lote1.tocadas);
      final promovida = lote2.tocadas.single;
      expect(promovida.valor, 150.00);
      expect(promovida.bairroDestino, 'Barão Geraldo');
      expect(promovida.status, 'rascunho');
    });
  });

  group('8 delimitação por card', () {
    test('dois cards: segmentos independentes, sem primeiro', () {
      final tela = [
        ...cardUber(valor: '20,00'),
        ...cardUber(
          categoria: 'Comfort',
          valor: '35,00',
          destino: 'Barão Geraldo, Campinas - SP',
        ),
      ];
      final leitura = interpretarTela(uber, tela, quando: em(0));
      expect(leitura!.valoresCandidatos, [20.00, 35.00]);
      // Principal não herda campo do primeiro (item 8).
      expect(leitura.valor, 0);
      expect(leitura.categoria, isEmpty);
      expect(leitura.bairroDestino, isEmpty);
      expect(leitura.extracaoAmbigua, isTrue);
      expect(leitura.exclusivaProvada, isFalse);
      expect(leitura.cardsSegmentados, hasLength(2));
      expect(leitura.cardsSegmentados[0].valor, 20.00);
      expect(leitura.cardsSegmentados[0].bairroDestino, 'Cambuí');
      expect(leitura.cardsSegmentados[1].valor, 35.00);
      expect(leitura.cardsSegmentados[1].categoria, 'Comfort');
      expect(leitura.cardsSegmentados[1].bairroDestino, 'Barão Geraldo');

      // Aceite sem identidade que separe: ambíguo, nenhum
      // segmento confirmado por posição.
      final r = rodar([ev(uber, 0, tela), ev(uber, 30, aceite())]);
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorConfirmado, 0);
      expect(temFalha(r, 'aceite-ambiguo'), isTrue);
      expect(r.cardsPendentes, hasLength(2));
    });

    test('lista sem segmento: categoria/bairro sem dono zeram', () {
      final tela = [
        'Opções de corridas',
        '99Pop',
        'R\$ 14,00',
        'R\$ 22,00',
        '3 min (1,0 km)',
        '15 min (8,0 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Escolher',
      ];
      final leitura = interpretarTela(app99, tela, quando: em(0));
      expect(leitura!.cardAmbiguo, isTrue);
      expect(leitura.extracaoAmbigua, isTrue);
      expect(leitura.categoria, isEmpty);
      expect(leitura.bairroDestino, isEmpty);
      expect(leitura.kmIda + leitura.kmDestino, 0);
      expect(leitura.tempoMin + leitura.tempoIdaMin, 0);
    });
  });

  group('2 exclusiva só com prova positiva', () {
    test('banner com "exclusivas" não prova', () {
      final leitura = interpretarTela(
        uber,
        cardUber(
          extras: const ['Ofertas exclusivas para você'],
          botoes: const [],
        ),
        quando: em(0),
      );
      expect(leitura!.exclusivaProvada, isFalse);
      expect(leitura.tipoOferta, 'desconhecida');
    });

    test('marcador de lista com Aceitar não prova', () {
      final leitura = interpretarTela(app99, [
        'Opções de corridas',
        ...cardUber(categoria: '99Pop'),
      ], quando: em(0));
      expect(leitura!.exclusivaProvada, isFalse);
      expect(leitura.tipoOferta, 'lista');
    });

    test('dois botões Aceitar não provam', () {
      final leitura = interpretarTela(
        uber,
        cardUber(botoes: const ['Aceitar', 'Aceitar']),
        quando: em(0),
      );
      expect(leitura!.exclusivaProvada, isFalse);
    });

    test('selo Exclusivo como linha própria prova', () {
      final leitura = interpretarTela(
        uber,
        cardUber(extras: const ['Exclusivo']),
        quando: em(0),
      );
      expect(leitura!.exclusivaProvada, isTrue);
      expect(leitura.tipoOferta, 'exclusiva');
    });

    test('vários valores derrubam a prova', () {
      final leitura = interpretarTela(
        uber,
        cardUber(extras: const ['R\$ 35,00']),
        quando: em(0),
      );
      expect(leitura!.valoresCandidatos.length, greaterThan(1));
      expect(leitura.exclusivaProvada, isFalse);
      expect(leitura.tipoOferta, isNot('exclusiva'));
    });
  });

  group('3 nova idêntica 65/120 vs releitura', () {
    test('65 s é releitura; 120 s é aparição nova com ciclo novo', () {
      final relido = rodar([ev(uber, 0, cardUber()), ev(uber, 65, cardUber())]);
      expect(relido.retratosOferta, 1);
      expect(relido.cardsPendentes, hasLength(1));

      final nova = rodar([ev(uber, 0, cardUber()), ev(uber, 120, cardUber())]);
      expect(nova.retratosOferta, 2);
      expect(nova.cardsPendentes, hasLength(1));
      final pendente = nova.cardsPendentes.values.single;
      expect(pendente.quandoMs, em(120).millisecondsSinceEpoch);

      final loteAceite = rodar(
        [ev(uber, 130, aceite())],
        cards: nova.cardsPendentes,
        tombstones: nova.tombstones,
      );
      expect(loteAceite.tocadas.single.valor, 18.50);
      expect(loteAceite.tocadas.single.cycleId, pendente.cycleId);
    });

    test('consumida: 65 s barra, 120 s reoferta idêntica entra', () {
      final lote1 = rodar([ev(uber, 0, cardUber()), ev(uber, 20, aceite())]);
      final barrada = rodar(
        [ev(uber, 85, cardUber())],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(barrada.retratosOferta, 0);
      expect(barrada.cardsPendentes, isEmpty);

      final reoferta = rodar(
        [ev(uber, 140, cardUber())],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(reoferta.retratosOferta, 1);
      expect(reoferta.cardsPendentes.values.single.valor, 18.50);
      expect(
        reoferta.cardsPendentes.values.single.cycleId,
        isNot(lote1.tocadas.single.cycleId),
      );
    });
  });

  group('5 placeholder fora da financeira', () {
    test('placeholder + final não cria registro com valor', () {
      final r = rodar([
        ev(uber, 0, const ['Card Uber sem texto exposto']),
        ev(uber, 300, const ['Você ganhou', 'R\$ 18,50']),
      ]);
      expect(r.tocadas, isEmpty);
    });

    test('placeholder + aceite: sem valor, sem cycle/capture dele', () {
      final lote1 = rodar([
        ev(uber, 0, const [
          'Card Uber sem texto exposto',
        ], captureId: 'cap-uber-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'),
      ]);
      final placeholder = lote1.cardsPendentes.values.single;
      final lote2 = rodar(
        [ev(uber, 20, aceite())],
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      final corrida = lote2.tocadas.single;
      expect(corrida.valor, 0);
      expect(corrida.valorDoCard, isFalse);
      expect(corrida.valorConfirmado, 0);
      expect(corrida.cycleId, isNot(placeholder.cycleId));
      expect(corrida.captureId, isNot(placeholder.captureId));
    });

    test('placeholder + andamento sem alvo: pendente sem valor', () {
      final r = rodar([
        ev(uber, 0, const ['Card Uber sem texto exposto']),
        ev(uber, 60, andamento()),
      ]);
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorDoCard, isFalse);
      expect(r.tocadas.single.valorConfirmado, 0);
    });
  });

  group('7 vínculo captura-ciclo', () {
    test('aceite com captura do primeiro card casa ele, não o último', () {
      const capA = 'cap-uber-11111111111111111111111111111111';
      const capB = 'cap-uber-22222222222222222222222222222222';
      final r = rodar([
        ev(uber, 0, cardUber(valor: '20,00'), captureId: capA),
        ev(
          uber,
          5,
          cardUber(valor: '35,00', destino: 'Barão Geraldo, Campinas - SP'),
          captureId: capB,
        ),
        ev(uber, 9, aceite(), captureId: capA),
      ]);
      expect(r.tocadas.single.valor, 20.00);
      expect(r.tocadas.single.captureId, capA);
    });

    test('retroativo: tombstone e registro com mesmo ciclo/captura', () {
      const capCard = 'cap-uber-33333333333333333333333333333333';
      final lote1 = rodar([
        ev(
          uber,
          0,
          aceite(['UberX', 'Centro, Campinas - SP', 'Cambuí, Campinas - SP']),
        ),
      ]);
      final lote2 = rodar([
        ev(uber, 30, ['Valor lido da tela', ...cardUber()], captureId: capCard),
      ], existentes: lote1.tocadas);
      final corrida = lote2.tocadas.single;
      expect(corrida.captureId, capCard);
      final tomb = lote2.tombstones.singleWhere(
        (t) => t.decisao == 'retroativo-consumido',
      );
      expect(tomb.cycleId, corrida.cycleId);
      expect(tomb.captureId, capCard);
    });

    test('linha de ciclo carrega a captura do evento', () {
      const cap = 'cap-uber-44444444444444444444444444444444';
      final r = rodar([ev(uber, 0, cardUber(), captureId: cap)]);
      expect(r.avisos.any((a) => a.contains('cap=$cap')), isTrue);
    });
  });

  group('11 tombstone acima de 200', () {
    test('250 consumidos: o primeiro continua barrando reprocesso', () {
      final eventos = <EventoLeitura>[];
      for (var i = 0; i < 250; i++) {
        final valor = '${10 + i},00';
        eventos.add(ev(uber, i * 10, cardUber(valor: valor)));
        eventos.add(ev(uber, i * 10 + 5, aceite()));
      }
      final lote1 = rodar(eventos);
      expect(lote1.tocadas, hasLength(250));
      expect(
        lote1.tombstones.where((t) => t.decisao == 'consumido').length,
        greaterThan(200),
      );
      final reprocesso = rodar(
        [ev(uber, 0, cardUber(valor: '10,00'))],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(reprocesso.retratosOferta, 0);
      expect(reprocesso.cardsPendentes, isEmpty);
    });
  });

  group('10 volume 100k', () {
    test('100k eventos sem farejo não viram quadrático', () {
      final eventos = [
        for (var i = 0; i < 100000; i++) ev(uber, i, const ['Mapa']),
      ];
      final relogio = Stopwatch()..start();
      final r = rodar(eventos);
      relogio.stop();
      expect(r.eventosSemFarejo, 100000);
      expect(r.tocadas, isEmpty);
      // Teto folgado: o que se prova é ausência de O(n²)
      // (antes, expirar varria tombstones a cada evento).
      expect(relogio.elapsed, lessThan(const Duration(seconds: 60)));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('100k tombstones: índice e poda limitam memória', () {
      final fila = FilaOfertas();
      for (var i = 0; i < 100000; i++) {
        fila.registrarTombstone(
          TombstoneDecisao(
            hashIdentidade: 'hash$i',
            app: 'Uber',
            cycleId: 'uber-${i.toString().padLeft(32, '0')}',
            captureId: 'cap-uber-${i.toString().padLeft(32, '0')}',
            decisao: 'consumido',
            quandoMs: t0.millisecondsSinceEpoch + i * 1000,
            expiraMs: t0.millisecondsSinceEpoch + i * 1000 + 45 * 60000,
          ),
        );
      }
      expect(fila.tombstones.length, lessThanOrEqualTo(5000));
      final ultimo = CardPendente(
        app: 'Uber',
        quandoMs: t0.millisecondsSinceEpoch + 99999 * 1000,
        valor: 10,
        captureId: 'cap-uber-${99999.toString().padLeft(32, '0')}',
      );
      expect(fila.tombstonePara(ultimo), isNotNull);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
  group('10/11 plausibilidade e formato monetário OCR', () {
    test('R\$ 480 sem km fica pendente, não vira valor da corrida', () {
      final leitura = interpretarTela(uber, const [
        'Valor lido da tela',
        'UberX',
        'R\$ 480',
        'Aceitar',
      ], quando: em(0));
      expect(leitura, isNotNull);
      expect(leitura!.valor, 0);
    });

    test('R\$ 1.234 é milhar, não R\$ 1,23', () {
      final leitura = interpretarTela(uber, const [
        'Valor lido da tela',
        'UberX',
        'R\$ 1.234',
        '50 km',
        '60 min',
        'Aceitar',
      ], quando: em(0));
      expect(leitura, isNotNull);
      expect(leitura!.valor, 1234.00);
    });
  });

  group('6/8 integridade do ciclo e taxa', () {
    test('aceite revisto após 21 min não divide a mesma corrida', () {
      const capCard = 'cap-card-21min-abcdef0123456789';
      final inicial = rodar([
        ev(uber, 0, const [
          'UberX',
          'R\$ 18,50',
          '25 min (1,2 km)',
          '40 min (6,0 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Aceitar',
        ], captureId: capCard),
        ev(uber, 20, aceite(), captureId: capCard),
      ]);
      final idOriginal = inicial.tocadas.single.id;
      final revisao = rodar([
        ev(uber, 21 * 60 + 20, const [
          'Corrida aceita',
          'R\$ 18,50',
          'Destino: Cambuí, Campinas - SP',
        ], captureId: capCard),
      ], existentes: inicial.tocadas, tombstones: inicial.tombstones);
      expect(revisao.tocadas.map((c) => c.id).toSet(), {idOriginal});
      expect(revisao.tocadas, hasLength(1));
      expect(revisao.tocadas.single.cancelada, isFalse);
      expect(revisao.tocadas.single.status, 'rascunho');
    });


    test('taxa de cancelamento comum é lida e contabilizada uma vez', () {
      final inicial = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
      ]);
      const cancelamento = [
        'Corrida cancelada',
        'Taxa de cancelamento R\$ 12,00',
      ];
      final resultado = rodar([
        ev(uber, 120, cancelamento),
        ev(uber, 150, cancelamento),
      ], existentes: inicial.tocadas, tombstones: inicial.tombstones);
      final taxas = resultado.tocadas.where(
        (c) => c.categoria.contains('cancelamento'),
      ).toList();
      expect(taxas, hasLength(1));
      expect(taxas.single.valor, 12.00);
    });

    test('taxa de reserva cancelada relida não cria segunda taxa', () {
      final inicial = rodar([
        ev(uber, 0, agendada()),
        ev(uber, 60, const ['Uber Reserve', 'Reserva aceita', 'Amanhã 6:40']),
      ]);
      final cancelamento = const [
        'Uber Reserve',
        'Reserva cancelada',
        'Amanhã 6:40',
        'Taxa de cancelamento R\$ 12,00',
      ];
      final resultado = rodar([
        ev(uber, 120, cancelamento),
        ev(uber, 150, cancelamento),
      ], existentes: inicial.tocadas, cards: inicial.cardsPendentes,
        tombstones: inicial.tombstones);
      final taxas = resultado.tocadas.where(
        (c) => c.categoria.contains('cancelamento'),
      ).toList();
      expect(taxas, hasLength(1));
      expect(taxas.single.valor, 12.00);
    });
  });

  group('3/5/7/9 regressões financeiras e de ciclo entre lotes', () {
    test('total do dia não substitui o ganho da última viagem', () {
      final leitura = interpretarTela(uber, const [
        'Última viagem',
        'Você ganhou R\$ 18,50',
        'Ganhos do dia',
        'R\$ 480,00',
      ], quando: em(0));
      expect(leitura, isNotNull);
      expect(leitura!.fase, FaseCorrida.encerrada);
      expect(leitura.valor, 18.50);
      expect(leitura.valorFinalInequivoco, isTrue);
    });

    test('aceite repetido após andamento não cancela corrida real', () {
      const capCard = 'cap-card-aceite-repetido-abcdef012345';
      final lote1 = rodar([
        ev(uber, 0, cardUber(), captureId: capCard),
        ev(uber, 20, aceite(), captureId: capCard),
        ev(uber, 3 * 60, andamento()),
      ]);
      expect(lote1.tocadas, hasLength(1));
      final corridaOriginal = lote1.tocadas.single;
      final lote2 = rodar([
        ev(uber, 6 * 60, aceite(), captureId: capCard),
      ], existentes: lote1.tocadas, tombstones: lote1.tombstones);
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, corridaOriginal.id);
      expect(lote2.tocadas.single.cancelada, isFalse);
      expect(lote2.tocadas.single.status, corridaOriginal.status);
    });

    test('andamento recebido em lote posterior atualiza a corrida aberta', () {
      final lote1 = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
      ]);
      final id = lote1.tocadas.single.id;
      final lote2 = rodar([
        ev(uber, 3 * 60, andamento()),
      ], existentes: lote1.tocadas, tombstones: lote1.tombstones);
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, id);
      expect(lote2.tocadas.single.atualizadaMs, em(3 * 60).millisecondsSinceEpoch);
    });

    test('histórico de cancelamento não fecha corrida atualmente aberta', () {
      final lote1 = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
      ]);
      final historico = rodar([
        ev(uber, 60, const [
          'Última viagem',
          'Corrida cancelada',
          'Taxa de cancelamento R\$ 12,00',
        ]),
      ], existentes: lote1.tocadas, tombstones: lote1.tombstones);
      expect(historico.tocadas, isEmpty);
      expect(lote1.tocadas.single.cancelada, isFalse);
    });
  });
    test('card recusado na espera não é associado ao aceite seguinte', () {
      final lote1 = rodar([
        ev(uber, 0, cardUber(valor: '35,00')),
        ev(uber, 20, const [
          'Preferências de solicitações',
          'Definir meu destino',
          'Status da solicitação',
        ]),
      ]);
      expect(lote1.cardsPendentes, isEmpty);
      final lote2 = rodar([
        ev(uber, 40, aceite()),
      ], existentes: lote1.tocadas, cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones);
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.valor, 0);
      expect(lote2.tocadas.single.valorDoCard, isFalse);
    });


}
