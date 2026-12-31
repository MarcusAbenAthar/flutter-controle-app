import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Motor novo, frente Dart (31/12/2026). Matriz de ENTRADA
/// BRUTA: toda tela é só List<String> como a árvore/OCR
/// entregaria; quem classifica é o parser, quem casa é o
/// pipeline, e as corridas existentes de cada lote são saída
/// do lote anterior. Nenhum objeto classificado à mão.
///
/// Fontes: desenho-motores-20261231.md,
/// investigacao-motor-card-20261231.md (furos F1/F2/F3/F6),
/// analise-feedback-13-20261231.md, pacote feedback 13 aberto
/// (árvore com "R$36,18" sem espaço e "21.12 km" com ponto;
/// imagem de outro card com três valores: principal,
/// R$/km e por espera; embarque em metros) e feedback 14
/// (confirmada voltando pra confirmação).
/// Sem nome de passageiro nem endereço completo: só bairro/
/// cidade fictícios de Campinas, como nos demais testes.
/// Limitações: sem flutter/dart na máquina do executor —
/// prova por leitura cuidadosa + CI do maestro; rua e OCR
/// real não provados por esta matriz.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 31, hh, mm, ss);

  EventoLeitura ev(
    String pacote,
    DateTime quando,
    List<String> textos, {
    String captureId = '',
  }) => EventoLeitura(
    quando: quando,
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

  ResultadoProcessamento continuar(
    ResultadoProcessamento anterior,
    List<EventoLeitura> eventos, {
    List<Corrida>? existentes,
  }) => rodar(
    eventos,
    existentes: existentes ?? anterior.tocadas,
    cards: anterior.cardsPendentes,
    tombstones: anterior.tombstones,
  );

  // Card exclusiva Comfort do feedback 13 (formatos reais da
  // árvore: R$ sem espaço, km com ponto decimal).
  List<String> cardExclusivaComfort() => [
    'Exclusivo',
    'Comfort',
    'R\$36,18',
    '11 min (4.1 km)',
    '25 min (21.12 km)',
    'Jardim Sao Bento, Campinas - SP',
    'Jardim Nova Europa, Campinas - SP',
    'Aceitar',
  ];

  List<String> toastAceita() => ['Corrida aceita'];

  group('1 parser: formatos reais e três valores no card', () {
    test('R\$36,18 sem espaço e 21.12 km com ponto extraem', () {
      final l = interpretarTela(uber, cardExclusivaComfort(), quando: h(11, 51));
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, 36.18);
      expect(l.valoresCandidatos, [36.18]);
      expect(l.kmIda, closeTo(4.1, 0.001));
      expect(l.kmDestino, closeTo(21.12, 0.001));
      expect(l.tempoIdaMin, 11);
      expect(l.tempoMin, 25);
      expect(l.exclusivaProvada, isTrue);
      expect(l.tipoOferta, 'exclusiva');
      expect(l.extracaoAmbigua, isFalse);
    });

    test('três valores: principal ancora, R\$/km e espera fora', () {
      // Imagem do pacote feedback 13 (outro card): principal
      // R$ 13,90, R$ 1,91/km, R$ 1,02 por espera, embarque
      // 2 min/648 m, viagem 13 min/6,6 km, dinâmico 1,7x.
      final l = interpretarTela(uber, [
        'Exclusivo',
        'UberX',
        'R\$13,90',
        'R\$ 1,91/km',
        'R\$ 1,02 por espera',
        'Preço dinâmico 1,7x',
        '2 min (648 m)',
        '13 min (6,6 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Aceitar',
      ], quando: h(11, 51));
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, 13.90);
      // R$/km e por espera NUNCA candidatos a valor.
      expect(l.valoresCandidatos, [13.90]);
      expect(l.kmIda, closeTo(0.648, 0.001));
      expect(l.kmDestino, closeTo(6.6, 0.001));
      expect(l.tempoIdaMin, 2);
      expect(l.tempoMin, 13);
      expect(l.exclusivaProvada, isTrue);
      expect(l.extracaoAmbigua, isFalse);
    });

    test('espera em outras grafias também nunca é candidata', () {
      for (final linhaEspera in [
        'Taxa de espera R\$ 1,02',
        'Espera: R\$ 1,02',
        'R\$ 1,02 de espera inclusa',
        'R\$ 1,91 / km',
      ]) {
        final l = interpretarTela(uber, [
          'Comfort',
          'R\$ 13,90',
          linhaEspera,
          '2 min (648 m)',
          '13 min (6,6 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Aceitar',
        ], quando: h(11, 51));
        expect(l, isNotNull, reason: linhaEspera);
        expect(l!.valor, 13.90, reason: linhaEspera);
        expect(l.valoresCandidatos, [13.90], reason: linhaEspera);
      }
    });

    test('total do dia rotulado no card nunca é valor', () {
      final l = interpretarTela(uber, [
        'Ganhos do dia R\$ 480,00',
        ...cardExclusivaComfort(),
      ], quando: h(11, 51));
      expect(l, isNotNull);
      expect(l!.valor, 36.18);
      expect(l.valoresCandidatos, [36.18]);
    });
  });

  group('F1 toast puro nunca cancela nem cria rascunho', () {
    test('toast repetido 2 min e 29 min depois: mesma corrida', () {
      final lote1 = rodar([
        ev(uber, h(11, 50), cardExclusivaComfort()),
        ev(uber, h(11, 51), toastAceita()),
      ]);
      final corrida = lote1.tocadas.single;
      expect(corrida.valor, 36.18);
      expect(corrida.status, 'rascunho');

      // >= 90 s antes do embarque plausível (12:02): a regra
      // v79 cancelava a boa e criava rascunho vazio.
      final lote2 = continuar(lote1, [ev(uber, h(11, 53), toastAceita())]);
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, corrida.id);
      expect(lote2.tocadas.single.status, 'rascunho');
      expect(lote2.tocadas.single.valor, 36.18);
      expect(lote2.tocadas.single.cancelada, isFalse);

      // > 20 min de silêncio: a regra dos 20 min também
      // separava e nascia rascunho novo do toast puro.
      final lote3 = continuar(lote2, [ev(uber, h(12, 20), toastAceita())]);
      expect(lote3.tocadas, hasLength(1));
      expect(lote3.tocadas.single.id, corrida.id);
      expect(lote3.tocadas.single.status, 'rascunho');
      expect(lote3.tocadas.single.valor, 36.18);
    });

    test('evidência positiva (card novo) ainda separa e cancela', () {
      final lote1 = rodar([
        ev(uber, h(11, 50), cardExclusivaComfort()),
        ev(uber, h(11, 51), toastAceita()),
      ]);
      final anterior = lote1.tocadas.single;

      // Card novo visto + toast: evidência positiva de corrida
      // nova muito antes do embarque plausível da anterior —
      // ela cancela (regra do cronômetro) e a nova nasce.
      final lote2 = continuar(lote1, [
        ev(uber, h(11, 53), [
          'Exclusivo',
          'UberX',
          'R\$ 18,50',
          '3 min (1,2 km)',
          '15 min (7,0 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Aceitar',
        ]),
        ev(uber, h(11, 54), toastAceita()),
      ]);
      expect(lote2.tocadas, hasLength(2));
      final fechada = lote2.tocadas.firstWhere((c) => c.id == anterior.id);
      expect(fechada.status, 'cancelada');
      final nova = lote2.tocadas.firstWhere((c) => c.id != anterior.id);
      expect(nova.valor, 18.50);
      expect(nova.status, 'rascunho');
      expect(nova.bairroDestino, 'Cambuí');
    });
  });

  group('F2 radar anterior não envenena exclusiva posterior', () {
    test('radar, exclusiva 1 min depois, aceite em 45 s casa', () {
      final lote = rodar([
        ev(uber, h(10, 0), [
          'Radar de viagens',
          'UberX',
          'R\$ 16,40',
          '9 min (5,2 km)',
          'Selecionar',
        ]),
        ev(uber, h(10, 1), cardExclusivaComfort()),
        // > 10 s da exclusiva: fora da sequência imediata, era
        // aceite-ambiguo R$ 0 pelo radar rivalizando em margem.
        ev(uber, h(10, 1, 45), toastAceita()),
      ]);
      final corrida = lote.tocadas.single;
      expect(corrida.valor, 36.18);
      expect(corrida.status, 'rascunho');
      expect(corrida.bairroDestino, 'Jardim Nova Europa');
      expect(
        lote.falhas.any((f) => f.motivo == 'aceite-ambiguo'),
        isFalse,
      );
      // Radar anterior expirou diante da exclusiva provada.
      expect(
        lote.cardsPendentes.values.any((c) => c.tipoOferta == 'radar'),
        isFalse,
      );
    });
  });

  group('F3 reserva cancelada pura', () {
    List<String> cardAgendada(String hora, String valor) => [
      'Solicitação de reserva',
      'Amanhã $hora',
      'Aceitar • R\$ $valor',
    ];

    test('casa na única agendada existente; ela morre e não promove', () {
      final lote1 = rodar([
        ev(uber, h(20, 0), cardAgendada('6:40', '120,00')),
        ev(uber, h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
      ]);
      final agendada = lote1.tocadas.single;
      expect(agendada.status, 'agendada');
      expect(agendada.valor, 120.00);

      final lote2 = continuar(lote1, [
        ev(uber, DateTime(2027, 1, 1, 5, 0), ['Reserva cancelada']),
      ]);
      // Mesma corrida, morta — nenhuma cancelada vazia ao lado.
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, agendada.id);
      expect(lote2.tocadas.single.status, 'cancelada');
      expect(lote2.tocadas.single.valor, 0);
      expect(lote2.tocadas.single.valorConfirmado, 0);

      // Embarque na janela não promove reserva cancelada:
      // nenhum ganho de R$ 120 confirma.
      final lote3 = continuar(
        lote2,
        [
          ev(uber, DateTime(2027, 1, 1, 6, 42), [
            'Encontro com passageiro',
            'Destino: Cambuí, Campinas - SP',
          ]),
        ],
        existentes: lote2.tocadas,
      );
      expect(
        lote3.tocadas.any(
          (c) => c.id == agendada.id && c.status != 'cancelada',
        ),
        isFalse,
      );
      expect(
        lote3.tocadas.fold<double>(0, (s, c) => s + c.valorConfirmado),
        0,
      );
    });

    test('sem agendada existente: nada nasce', () {
      final lote = rodar([
        ev(uber, h(5, 0), ['Reserva cancelada']),
      ]);
      expect(lote.tocadas, isEmpty);
    });

    test('duas agendadas: puro não cancela nenhuma no chute', () {
      final lote1 = rodar([
        ev(uber, h(20, 0), cardAgendada('6:40', '120,00')),
        ev(uber, h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
        ev(uber, h(20, 5), cardAgendada('14:35', '55,09')),
        ev(uber, h(20, 6), ['Reserva aceita', 'Amanhã 14:35']),
      ]);
      expect(lote1.tocadas, hasLength(2));
      final lote2 = continuar(lote1, [
        ev(uber, DateTime(2027, 1, 1, 5, 0), ['Reserva cancelada']),
      ]);
      expect(lote2.tocadas, isEmpty);
    });
  });

  group('F6 OCR tardio mesmo captureId após encerrada sem valor', () {
    const captura = 'cap-motor-novo-0123456789abcdef01234567';

    List<String> cardSemValor() => [
      'Comfort',
      '11 min (4,1 km)',
      '25 min (21,3 km)',
      'Jardim Sao Bento, Campinas - SP',
      'Jardim Nova Europa, Campinas - SP',
      'Aceitar',
    ];

    test('plausível completa e promove pra fechada confirmada', () {
      final lote1 = rodar([
        ev(uber, h(11, 51), cardSemValor(), captureId: captura),
        ev(uber, h(11, 51, 30), toastAceita()),
      ]);
      final semValor = lote1.tocadas.single;
      expect(semValor.valor, 0);
      expect(semValor.captureId, captura);

      final lote2 = continuar(lote1, [
        ev(uber, h(12, 20), ['Como foi a viagem?']),
      ]);
      expect(lote2.tocadas.single.status, 'pendente-valor');
      expect(lote2.tocadas.single.valorConfirmado, 0);

      final lote3 = continuar(lote2, [
        ev(
          uber,
          h(12, 21),
          [
            'Valor lido da tela',
            'Comfort',
            'R\$36,18',
            '11 min (4,1 km)',
            '25 min (21,3 km)',
            'Jardim Sao Bento, Campinas - SP',
            'Jardim Nova Europa, Campinas - SP',
            'Aceitar',
          ],
          captureId: captura,
        ),
      ]);
      final completada = lote3.tocadas.single;
      expect(completada.id, semValor.id);
      expect(completada.valor, 36.18);
      expect(completada.status, 'fechada');
      expect(completada.confirmado, isTrue);
      expect(completada.valorConfirmado, 36.18);
      expect(completada.reajusteAConfirmar, isFalse);

      // Releitura idêntica do mesmo OCR: idempotente, segue
      // confirmada, sem duplicar.
      final lote4 = continuar(lote3, [
        ev(
          uber,
          h(12, 22),
          [
            'Valor lido da tela',
            'Comfort',
            'R\$36,18',
            '11 min (4,1 km)',
            '25 min (21,3 km)',
            'Jardim Sao Bento, Campinas - SP',
            'Jardim Nova Europa, Campinas - SP',
            'Aceitar',
          ],
          captureId: captura,
        ),
      ]);
      expect(lote4.tocadas, hasLength(1));
      expect(lote4.tocadas.single.id, semValor.id);
      expect(lote4.tocadas.single.confirmado, isTrue);
      expect(lote4.tocadas.single.valor, 36.18);
    });

    test('implausível não confirma: fecha conferir fora do bruto', () {
      final lote1 = rodar([
        ev(uber, h(11, 51), cardSemValor(), captureId: captura),
        ev(uber, h(11, 51, 30), toastAceita()),
      ]);
      final lote2 = continuar(lote1, [
        ev(uber, h(12, 20), ['Como foi a viagem?']),
      ]);
      expect(lote2.tocadas.single.status, 'pendente-valor');

      final lote3 = continuar(lote2, [
        ev(
          uber,
          h(12, 21),
          [
            'Valor lido da tela',
            'Comfort',
            'R\$ 370,51',
            '2 min (0,5 km)',
            'Aceitar',
          ],
          captureId: captura,
        ),
      ]);
      final marcada = lote3.tocadas.single;
      expect(marcada.confirmado, isFalse);
      expect(marcada.valorConfirmado, 0);
      expect(marcada.reajusteAConfirmar, isTrue);
    });
  });

  group('feedback 14: confirmada é estado final', () {
    test('releitura da encerrada não devolve pra confirmação', () {
      final lote1 = rodar([
        ev(uber, h(11, 50), cardExclusivaComfort()),
        ev(uber, h(11, 51), toastAceita()),
        // Encerrada sem valor, duração compatível com o card
        // (11 + 25 = 36 min): confirma o valor do card sem
        // valorFinalVisto — era o buraco do feedback 14.
        ev(uber, h(12, 27), ['Como foi a viagem?']),
      ]);
      final confirmada = lote1.tocadas.single;
      expect(confirmada.status, 'fechada');
      expect(confirmada.valor, 36.18);
      expect(confirmada.confirmado, isTrue);
      expect(confirmada.valorFinalVisto, 0);

      // Revisitada com valor maior (total do dia infiltrado):
      // não muda valor, não volta pra conferir.
      final lote2 = continuar(lote1, [
        ev(uber, h(12, 30), ['Última viagem', 'Você ganhou R\$ 480,00']),
      ]);
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, confirmada.id);
      expect(lote2.tocadas.single.valor, 36.18);
      expect(lote2.tocadas.single.status, 'fechada');
      expect(lote2.tocadas.single.confirmado, isTrue);
      expect(lote2.tocadas.single.reajusteAConfirmar, isFalse);

      // Reprocessar a mesma encerrada de novo: idempotente.
      final lote3 = continuar(lote2, [
        ev(uber, h(12, 31), ['Como foi a viagem?']),
        ev(uber, h(12, 32), ['Última viagem', 'Você ganhou R\$ 480,00']),
      ]);
      expect(lote3.tocadas, hasLength(1));
      expect(lote3.tocadas.single.id, confirmada.id);
      expect(lote3.tocadas.single.valor, 36.18);
      expect(lote3.tocadas.single.confirmado, isTrue);
    });
  });

  group('7 aceite repetido idempotente', () {
    test('aceite com campos idênticos repetido não duplica', () {
      List<String> aceiteComCampos() => [
        'Corrida aceita',
        'Comfort',
        'Ganho estimado R\$ 36,18',
        'Destino: Jardim Nova Europa, Campinas - SP',
      ];
      final lote1 = rodar([
        ev(uber, h(11, 50), cardExclusivaComfort()),
        ev(uber, h(11, 51), aceiteComCampos()),
      ]);
      final corrida = lote1.tocadas.single;
      expect(corrida.valor, 36.18);

      final lote2 = continuar(lote1, [
        ev(uber, h(11, 58), aceiteComCampos()),
        ev(uber, h(12, 5), toastAceita()),
      ]);
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, corrida.id);
      expect(lote2.tocadas.single.valor, 36.18);
      expect(lote2.tocadas.single.cancelada, isFalse);
    });
  });

  group('8 olhos separados Uber x 99', () {
    test('vocabulário do outro app não contamina categoria/tipo', () {
      // Selo Exclusivo na 99 não prova exclusiva; Comfort na
      // 99 não é categoria dela.
      final l99 = interpretarTela(app99, [
        'Exclusivo',
        'Comfort',
        '99Pop',
        'R\$ 14,00',
        '5 min (2,0 km)',
        '15 min (7,0 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Aceitar',
      ], quando: h(10, 0));
      expect(l99, isNotNull);
      expect(l99!.categoria, '99Pop');
      expect(l99.exclusivaProvada, isFalse);
      expect(l99.tipoOferta, isNot('exclusiva'));
      expect(l99.tipoOferta, isNot('radar'));

      // Escolher/99Pop numa tela Uber não vira lista nem
      // categoria 99.
      final lUber = interpretarTela(uber, [
        '99Pop',
        'Comfort',
        'R\$ 36,18',
        '11 min (4,1 km)',
        '25 min (21,3 km)',
        'Jardim Sao Bento, Campinas - SP',
        'Jardim Nova Europa, Campinas - SP',
        'Escolher',
      ], quando: h(10, 0));
      expect(lUber, isNotNull);
      expect(lUber!.categoria, 'Comfort');
      expect(lUber.tipoOferta, isNot('lista'));
    });

    test('aceite de um app não casa nem apaga retrato do outro', () {
      final lote1 = rodar([
        ev(uber, h(10, 0), [
          'Exclusivo',
          'UberX',
          'R\$ 20,00',
          '3 min (1,2 km)',
          '15 min (7,0 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Aceitar',
        ]),
        ev(app99, h(10, 0, 30), [
          'Opções de corridas',
          '99Pop',
          'R\$ 14,00',
          '5 min (2,0 km)',
          '15 min (7,0 km)',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
          'Escolher',
        ]),
      ]);
      expect(lote1.tocadas, isEmpty);
      expect(lote1.cardsPendentes.values, hasLength(2));

      // Aceite Uber casa só o retrato Uber; o da 99 fica.
      final lote2 = continuar(lote1, [ev(uber, h(10, 1), toastAceita())]);
      final corridaUber = lote2.tocadas.single;
      expect(corridaUber.origem, 'Uber');
      expect(corridaUber.valor, 20.00);
      expect(
        lote2.cardsPendentes.values.where((c) => c.app == '99'),
        hasLength(1),
      );
      expect(
        lote2.cardsPendentes.values.single.tipoOferta,
        'lista',
      );

      // Aceite 99 casa o retrato 99, sem tocar na Uber aberta.
      final lote3 = continuar(lote2, [ev(app99, h(10, 2), toastAceita())]);
      final corrida99 = lote3.tocadas.single;
      expect(corrida99.origem, '99');
      expect(corrida99.valor, 14.00);
      expect(corrida99.categoria, '99Pop');
    });
  });
}
