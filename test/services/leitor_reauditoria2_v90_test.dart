import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Reauditoria 2 GPT (30/12 noite, SHA 3c5fe89 reprovado):
/// cenários dele reproduzidos em entrada bruta, ordem
/// 2 → 4 → 9 → 11 → 12 → 8 → 1 + plausibilidade Harley v90.
void main() {
  const uber = 'com.ubercab.driver';
  final t0 = DateTime(2026, 12, 30, 12);

  DateTime em(int segundos) => t0.add(Duration(seconds: segundos));

  EventoLeitura ev(int segundos, List<String> textos) =>
      EventoLeitura(quando: em(segundos), pacote: uber, textos: textos);

  ResultadoProcessamento rodar(
    List<EventoLeitura> eventos, {
    List<Corrida> existentes = const [],
    List<TombstoneDecisao> tombstones = const [],
  }) => processarEventosLeituraDetalhado(
    existentes: existentes,
    eventos: eventos,
    tombstonesIniciais: tombstones,
  );

  List<String> card({
    String categoria = 'UberX',
    String valor = '18,50',
    String destino = 'Cambuí, Campinas - SP',
    List<String> extras = const [],
  }) => [
    categoria,
    'R\$ $valor',
    '4 min (1,2 km)',
    '12 min (6,0 km)',
    'Centro, Campinas - SP',
    destino,
    ...extras,
    'Aceitar',
  ];

  List<String> aceite([List<String> extras = const []]) => [
    'Corrida aceita',
    ...extras,
  ];

  List<String> andamentoSemIdentidade() => [
    'A caminho do destino',
    'Destino de [nome]',
    '8 min',
    '4,0 km',
  ];

  bool temFalha(ResultadoProcessamento r, String motivo) =>
      r.falhas.any((f) => f.motivo == motivo);

  group('2 exclusiva Dart: um Aceitar não prova', () {
    test('Aceitar sozinho é desconhecida e não dispensa margem', () {
      final leitura = interpretarTela(uber, card(), quando: em(0));
      expect(leitura!.tipoOferta, 'desconhecida');
      expect(leitura.exclusivaProvada, isFalse);

      // Dois cards Aceitar em sequência rápida: sem selo, a
      // sequência não casa a última por proximidade.
      final r = rodar([
        ev(0, card(valor: '20,00')),
        ev(5, card(valor: '35,00', destino: 'Barão Geraldo, Campinas - SP')),
        ev(9, aceite()),
      ]);
      expect(r.tocadas.single.valor, 0);
      expect(temFalha(r, 'aceite-ambiguo'), isTrue);
    });

    test('selo Exclusivo com valor e tempo/km prova', () {
      final leitura = interpretarTela(
        uber,
        card(extras: const ['Exclusivo']),
        quando: em(0),
      );
      expect(leitura!.tipoOferta, 'exclusiva');
      expect(leitura.exclusivaProvada, isTrue);
    });
  });

  group('4 andamento único rascunho sem identidade', () {
    test('único aberto: só relógio, sem dinheiro nem duplicar', () {
      final lote1 = rodar([ev(0, card()), ev(20, aceite())]);
      final alvo = lote1.tocadas.single;
      final lote2 = rodar(
        [ev(300, andamentoSemIdentidade())],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      // Fusão v91 (furo 7 Claude × item 4): relógio atualiza,
      // valor não muda, nenhum registro novo.
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.id, alvo.id);
      expect(lote2.tocadas.single.valor, 18.50);
      expect(
        lote2.tocadas.single.atualizadaMs,
        em(300).millisecondsSinceEpoch,
      );
      expect(
        temFalha(lote2, 'andamento-sem-identidade-relogio'),
        isTrue,
      );
    });

    test('categoria sozinha também só atualiza relógio', () {
      final lote1 = rodar([ev(0, card()), ev(20, aceite())]);
      final lote2 = rodar(
        [
          ev(300, [...andamentoSemIdentidade(), 'UberX']),
        ],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas, hasLength(1));
      expect(lote2.tocadas.single.valor, 18.50);
      expect(
        temFalha(lote2, 'andamento-sem-identidade-relogio'),
        isTrue,
      );
    });
  });

  group('9 promoção agendada: tempo não é identidade', () {
    List<String> agendada() => [
      'Solicitação de reserva',
      'Uber Reserve: Comfort',
      'Amanhã 6:40',
      '48 min (46,5 km)',
      'Destino: Cambuí, Campinas - SP',
      'Aceitar • R\$ 120,00',
    ];

    test('única agendada + embarque sem identidade não promove', () {
      final lote1 = rodar([
        ev(0, agendada()),
        ev(60, const ['Reserva aceita', 'Amanhã 6:40']),
      ]);
      expect(lote1.tocadas.single.status, 'agendada');
      // Embarque no horário, sem destino/categoria/valor:
      // tempo sozinho não confirma ganho.
      final lote2 = rodar(
        [
          ev(67320, const ['Encontro com [nome]']),
        ],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas.where((c) => c.valorConfirmado > 0), isEmpty);
      expect(temFalha(lote2, 'agendada-ambigua'), isTrue);
    });

    test('embarque com destino promove (legítimo)', () {
      final lote1 = rodar([
        ev(0, agendada()),
        ev(60, const ['Reserva aceita', 'Amanhã 6:40']),
      ]);
      final lote2 = rodar(
        [
          ev(67320, const [
            'Encontro com [nome]',
            'Destino: Cambuí, Campinas - SP',
          ]),
        ],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas.single.status, 'rascunho');
      expect(lote2.tocadas.single.valor, 120.00);
    });
  });

  group('11 tombstones vivos nunca removidos pelo teto', () {
    test('rajada acima do teto mantém todos os vivos barrando', () {
      final fila = FilaOfertas();
      final agora = em(0).millisecondsSinceEpoch;
      const total = FilaOfertas.tetoTombstones + 500;
      for (var i = 0; i < total; i++) {
        fila.registrarTombstone(
          TombstoneDecisao(
            hashIdentidade: 'assinatura-$i',
            app: 'Uber',
            decisao: 'consumido',
            quandoMs: agora,
            expiraMs: agora + 45 * 60 * 1000,
            cycleId: 'ciclo-$i',
            captureId: 'captura-$i',
          ),
        );
      }
      expect(fila.tombstones.length, total);
      // O mais antigo continua barrando.
      expect(
        fila.tombstones.any((t) => t.hashIdentidade == 'assinatura-0'),
        isTrue,
      );
      // Expirado sai na poda; vivo fica.
      fila.registrarTombstone(
        TombstoneDecisao(
          hashIdentidade: 'assinatura-nova',
          app: 'Uber',
          decisao: 'consumido',
          quandoMs: agora + 46 * 60 * 1000,
          expiraMs: agora + 91 * 60 * 1000,
          cycleId: 'ciclo-novo',
          captureId: 'captura-nova',
        ),
      );
      expect(fila.tombstones.length, 1);
      expect(fila.tombstones.single.hashIdentidade, 'assinatura-nova');
    });
  });

  group('12 notificação consome decisão do motor Dart', () {
    test('aceiteMs zero nunca avisa, mesmo com snapshot', () {
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: 100000,
          aceiteMs: 0,
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: 90000,
        ),
        DecisaoAvisoAnotada.silenciosa,
      );
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: 100000,
          aceiteMs: 100000,
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: 90000,
        ),
        DecisaoAvisoAnotada.avisar,
      );
    });

    test('corrida sem identidade de ciclo/captura não avisa', () {
      final semIdentidade = Corrida(
        data: '2026-12-30',
        hora: '12:00',
        valor: 18.50,
        origem: 'Uber',
        automatica: true,
        status: 'rascunho',
        inicioMs: em(20).millisecondsSinceEpoch,
      );
      expect(
        deveAvisarAnotada(antes: null, depois: semIdentidade, agora: em(30)),
        isFalse,
      );
      final comIdentidade = semIdentidade.copiarCom(
        cycleId: 'ciclo-1',
        captureId: 'captura-1',
      );
      expect(
        deveAvisarAnotada(antes: null, depois: comIdentidade, agora: em(30)),
        isTrue,
      );
    });
  });

  group('8 card aceito com identidade estrutural', () {
    final telaDoisCards = [
      ...card(valor: '20,00'),
      ...card(
        categoria: 'Comfort',
        valor: '35,00',
        destino: 'Barão Geraldo, Campinas - SP',
      ),
    ];

    test('aceite com destino casa o segmento certo', () {
      final r = rodar([
        ev(0, telaDoisCards),
        ev(30, aceite(['Comfort', 'Barão Geraldo, Campinas - SP'])),
      ]);
      expect(r.tocadas.single.valor, 35.00);
      expect(r.tocadas.single.categoria, 'Comfort');
      expect(r.tocadas.single.bairroDestino, 'Barão Geraldo');
    });

    test('aceite sem identidade não confirma o primeiro', () {
      final r = rodar([ev(0, telaDoisCards), ev(30, aceite())]);
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorConfirmado, 0);
      expect(temFalha(r, 'aceite-ambiguo'), isTrue);
      expect(r.cardsPendentes, hasLength(2));
    });
  });

  group('1 categoria sozinha não aprova retroativo', () {
    test('única corrida mesma categoria perto: recusado', () {
      final lote1 = rodar([
        ev(0, aceite(['UberX'])),
      ]);
      final lote2 = rodar(
        [
          ev(30, ['Valor lido da tela', ...card()]),
        ],
        existentes: lote1.tocadas,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas, isEmpty);
      expect(lote2.valoresDoCard, 0);
    });
  });

  group('plausibilidade valor absurdo em toda fonte (Harley)', () {
    test('árvore R\$ 370,51 / 0,5 km / 2 min vira conferir', () {
      final tela = [
        'Comfort',
        'R\$ 370,51',
        '1 min (0,2 km)',
        '2 min (0,5 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Aceitar',
      ];
      final leitura = interpretarTela(uber, tela, quando: em(0));
      expect(leitura!.valor, 370.51);
      expect(leitura.valorImplausivel, isTrue);

      final r = rodar([ev(0, tela), ev(20, aceite())]);
      final corrida = r.tocadas.single;
      // Valor preservado e editável, fora do bruto confirmado.
      expect(corrida.valor, 370.51);
      expect(corrida.reajusteAConfirmar, isTrue);
      expect(corrida.reajusteMotivo, 'valor-implausivel');
      expect(corrida.valorConfirmado, 0);
    });

    test('candidato são vence total absurdo na mesma tela', () {
      final tela = [
        'Comfort',
        'R\$ 370,51',
        'R\$ 15,16',
        '1 min (0,2 km)',
        '2 min (0,5 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Aceitar',
      ];
      final leitura = interpretarTela(uber, tela, quando: em(0));
      expect(leitura!.valor, isNot(370.51));
      final r = rodar([ev(0, tela), ev(20, aceite())]);
      expect(r.tocadas.single.valorConfirmado, 0);
      expect(r.tocadas.single.valor, isNot(370.51));
    });

    test('valor alto legítimo com km compatível confirma', () {
      final tela = [
        'Comfort',
        'R\$ 180,00',
        '5 min (2,0 km)',
        '55 min (70,0 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Aceitar',
      ];
      final leitura = interpretarTela(uber, tela, quando: em(0));
      expect(leitura!.valorImplausivel, isFalse);
      final r = rodar([ev(0, tela), ev(20, aceite())]);
      expect(r.tocadas.single.valor, 180.00);
      expect(r.tocadas.single.reajusteAConfirmar, isFalse);
    });
  });
}
