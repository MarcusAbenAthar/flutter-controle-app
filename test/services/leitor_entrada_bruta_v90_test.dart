import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Matriz T01-T30 de ENTRADA BRUTA (integridade v90).
///
/// Regra da matriz: toda tela nasce de um builder que devolve
/// somente `List<String>` (textos como a árvore/OCR entregaria).
/// Nenhum cenário monta objeto já classificado à mão nem declara
/// o tipo da oferta no builder — quem classifica é o parser, quem
/// casa é o pipeline, e as corridas "existentes" de cada lote são
/// sempre saída de um lote anterior do próprio pipeline.
///
/// Limitações declaradas (nativo sem API Dart executável no host):
/// - captura de tela, OCR real, temporização de retry e redução
///   da imagem vivem no Java; aqui entram os espelhos puros que
///   já existem (decisão de pular mesma aparição do detector,
///   decisão de aviso, montagem/truncamento do pacote) e o
///   equivalente no pipeline (marcador de OCR, captureId,
///   placeholder, imagem em base64 declarada fora quando não
///   cabe). Screenshot/OCR de aparelho não é provado por esta
///   matriz.
/// - notificação Android (heads-up, ID, som) não roda no host;
///   a decisão pura espelhada e o texto do aviso são provados.
/// - restart é simulado por serialização JSON de corridas,
///   retratos pendentes e tombstones entre lotes, que é o que
///   atravessa o reinício do processo.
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

  // ---- Builders de tela: só List<String> ----

  List<String> cardUber({
    String categoria = 'UberX',
    String valor = '18,50',
    String ida = '4 min (1,2 km)',
    String viagem = '12 min (6,0 km)',
    String embarque = 'Centro, Campinas - SP',
    String destino = 'Cambuí, Campinas - SP',
    List<String> extras = const [],
    List<String> botoes = const ['Aceitar'],
  }) => [
    if (categoria.isNotEmpty) categoria,
    if (valor.isNotEmpty) 'R\$ $valor',
    if (ida.isNotEmpty) ida,
    if (viagem.isNotEmpty) viagem,
    if (embarque.isNotEmpty) embarque,
    if (destino.isNotEmpty) destino,
    ...extras,
    ...botoes,
  ];

  List<String> cardSemMarcador({
    String valor = '20,00',
    String destino = 'Cambuí, Campinas - SP',
  }) => cardUber(valor: valor, destino: destino, botoes: const []);

  List<String> radar({String valor = '16,40'}) => [
    'Radar de viagens',
    ...cardUber(
      valor: valor,
      ida: '9 min (5,2 km)',
      viagem: '',
      embarque: '',
      destino: '',
      botoes: const ['Selecionar'],
    ),
  ];

  List<String> lista99({
    List<String> valores = const ['14,00'],
    String destino = 'Cambuí, Campinas - SP',
  }) => [
    'Opções de corridas',
    '99Pop',
    for (final v in valores) 'R\$ $v',
    '3 min (1,0 km)',
    '15 min (8,0 km)',
    'Centro, Campinas - SP',
    destino,
    'Escolher',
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

  List<String> espera() => [
    'Preferências de solicitações',
    'Definir meu destino',
    'Status da solicitação',
  ];

  List<String> ocr(List<String> linhas) => ['Valor lido da tela', ...linhas];

  List<String> placeholderUber() => ['Card Uber sem texto exposto'];

  List<String> agendadaReal() => [
    'Solicitação de reserva',
    'Uber Reserve: Comfort',
    'Amanhã 6:40',
    '48 min (46,5 km)',
    'Destino: Cambuí, Campinas - SP',
    'Aceitar • R\$ 120,00',
  ];

  bool temFalha(ResultadoProcessamento r, String motivo) =>
      r.falhas.any((f) => f.motivo == motivo);

  group('retroativo (OCR que conclui depois do aceite)', () {
    test('T01 retroativo legítimo aplica valor do card ao aceite', () {
      final lote1 = rodar([
        ev(
          uber,
          0,
          aceite(['UberX', 'Centro, Campinas - SP', 'Cambuí, Campinas - SP']),
        ),
      ]);
      final semValor = lote1.tocadas.single;
      expect(semValor.valor, 0);
      expect(semValor.categoria, 'UberX');

      final lote2 = rodar([
        ev(
          uber,
          30,
          ocr(cardUber()),
          captureId: 'cap-uber-0123456789abcdef0123456789abcdef',
        ),
      ], existentes: lote1.tocadas);
      final corrida = lote2.tocadas.single;
      expect(corrida.id, semValor.id);
      expect(corrida.valor, 18.50);
      expect(corrida.valorDoCard, isTrue);
      expect(corrida.valorLidoDaTela, isTrue);
      expect(corrida.cycleId, semValor.cycleId);
      expect(lote2.valoresDoCard, 1);
      expect(lote2.valoresLidosDaTela, 1);
      expect(lote2.cardsPendentes, isEmpty);
      expect(
        lote2.tombstones.any((t) => t.decisao == 'retroativo-consumido'),
        isTrue,
      );
    });

    test('T02 retroativo ambíguo recusa e não registra candidato', () {
      final lote1 = rodar([
        ev(uber, 0, aceite(['UberX'])),
      ]);
      // Card de outra categoria, sem marcador de tipo e com
      // km/tempo sem dono: evidência abaixo do piso.
      final tela = <String>[
        'Nova solicitação',
        'Comfort',
        'R\$ 30,00',
        '2,0 km',
        '8,0 km',
        '30,0 km',
        '5 min',
      ];
      final leitura = interpretarTela(uber, tela, quando: em(30));
      expect(leitura!.fase, FaseCorrida.oferta);
      expect(leitura.tipoOferta, 'desconhecida');
      expect(leitura.extracaoAmbigua, isTrue);

      final lote2 = rodar([ev(uber, 30, tela)], existentes: lote1.tocadas);
      expect(lote2.tocadas, isEmpty);
      expect(lote2.cardsPendentes, isEmpty);
      expect(lote2.valoresDoCard, 0);
      expect(temFalha(lote2, 'retroativo-ambiguo'), isTrue);
      expect(lote2.tombstones.any((t) => t.decisao == 'ambiguo'), isTrue);
      expect(lote1.tocadas.single.valor, 0);
    });

    test('T03 card da encadeada não volta retroativo na anterior', () {
      final lote1 = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
        ev(uber, 480, andamento()),
      ]);
      final anterior = lote1.tocadas.single;
      expect(anterior.valor, 18.50);

      // Card novo visto durante o andamento: é da próxima.
      final lote2 = rodar([
        ev(
          uber,
          540,
          cardUber(valor: '35,00', destino: 'Barão Geraldo, Campinas - SP'),
        ),
      ], existentes: lote1.tocadas);
      expect(lote2.tocadas, isEmpty);
      expect(lote2.cardsPendentes.values.single.valor, 35.00);
      final cycleEncadeada = lote2.cardsPendentes.values.single.cycleId;

      final lote3 = rodar(
        [ev(uber, 600, aceite())],
        existentes: lote1.tocadas,
        cards: lote2.cardsPendentes,
        tombstones: lote2.tombstones,
      );
      expect(lote3.tocadas, hasLength(2));
      final fechada = lote3.tocadas.singleWhere((c) => c.id == anterior.id);
      final nova = lote3.tocadas.singleWhere((c) => c.id != anterior.id);
      expect(fechada.valor, 18.50);
      expect(fechada.status, 'fechada');
      expect(nova.valor, 35.00);
      expect(nova.cycleId, cycleEncadeada);
      expect(nova.bairroDestino, 'Barão Geraldo');
    });
  });

  group('OCR tardio vinculado ao aceite', () {
    test('completa km, tempo e locais no registro pelo captureId exato', () {
      const captureId = 'cap-uber-complemento-0123456789abcdef';
      final ofertaInicial = cardUber(
        ida: '',
        viagem: '',
        embarque: '',
        destino: '',
      );
      final lote1 = rodar([
        ev(uber, 0, ofertaInicial, captureId: captureId),
        ev(uber, 20, aceite()),
      ]);
      final aceita = lote1.tocadas.single;
      expect(aceita.valor, 18.50);
      expect(aceita.captureId, captureId);
      expect(aceita.kmDestino, 0);

      final lote2 = rodar([
        ev(
          uber,
          30,
          ocr(cardUber()),
          captureId: captureId,
        ),
      ], existentes: lote1.tocadas, tombstones: lote1.tombstones);

      final completada = lote2.tocadas.single;
      expect(completada.id, aceita.id);
      expect(completada.cycleId, aceita.cycleId);
      expect(completada.valor, 18.50);
      expect(completada.kmIda, 1.2);
      expect(completada.kmDestino, 6.0);
      expect(completada.tempoIdaMin, 4);
      expect(completada.tempoEstimadoMin, 12);
      expect(completada.bairroEmbarque, 'Centro');
      expect(completada.bairroDestino, 'Cambuí');
      expect(completada.captureId, captureId);
      expect(lote2.cardsPendentes, isEmpty);
      expect(temFalha(lote2, 'retroativo-tombstone'), isFalse);
    });
  });

  group('marcador, exclusiva, radar, relido, gêmeo, andamento', () {
    test('T04 ausência de marcador não vira exclusiva nem dispensa '
        'margem', () {
      final leitura = interpretarTela(uber, cardSemMarcador(), quando: em(0));
      expect(leitura!.fase, FaseCorrida.oferta);
      expect(leitura.tipoOferta, 'desconhecida');
      expect(leitura.exclusivaProvada, isFalse);

      final r = rodar([
        ev(uber, 0, cardSemMarcador(valor: '20,00')),
        ev(
          uber,
          120,
          cardSemMarcador(
            valor: '35,00',
            destino: 'Barão Geraldo, Campinas - SP',
          ),
        ),
        ev(uber, 180, aceite()),
      ]);
      // Dois candidatos viáveis sem evidência que separe:
      // aceite nasce sem valor, nada é herdado no chute.
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorDoCard, isFalse);
      expect(temFalha(r, 'aceite-ambiguo'), isTrue);
      expect(temFalha(r, 'tipo-desconhecido'), isTrue);
      expect(r.cardsPendentes, hasLength(2));
      expect(r.tombstones.where((t) => t.decisao == 'ambiguo'), hasLength(2));
    });

    test('T05 exclusiva provada em sequência imediata casa a última '
        'exibida', () {
      final leitura = interpretarTela(
        uber,
        cardUber(extras: const ['Exclusivo']),
        quando: em(0),
      );
      expect(leitura!.tipoOferta, 'exclusiva');
      expect(leitura.exclusivaProvada, isTrue);

      final r = rodar([
        ev(uber, 0, cardUber(valor: '20,00', extras: const ['Exclusivo'])),
        ev(
          uber,
          5,
          cardUber(
            valor: '35,00',
            destino: 'Barão Geraldo, Campinas - SP',
            extras: const ['Exclusivo'],
          ),
        ),
        ev(uber, 9, aceite()),
      ]);
      expect(r.tocadas.single.valor, 35.00);
      expect(r.tocadas.single.bairroDestino, 'Barão Geraldo');
      expect(temFalha(r, 'aceite-ambiguo'), isFalse);
      expect(r.cardsPendentes, isEmpty);
      expect(r.tombstones.where((t) => t.decisao == 'consumido'), hasLength(2));
    });

    test('T06 radar sem selecionar não registra e expira na espera', () {
      final leitura = interpretarTela(uber, radar(), quando: em(0));
      expect(leitura!.fase, FaseCorrida.oferta);
      expect(leitura.tipoOferta, 'radar');
      expect(leitura.aceiteForte, isFalse);
      expect(leitura.exclusivaProvada, isFalse);

      final lote1 = rodar([ev(uber, 0, radar())]);
      expect(lote1.tocadas, isEmpty);
      expect(lote1.cardsPendentes.values.single.tipoOferta, 'radar');

      final lote2 = rodar(
        [ev(uber, 300, espera())],
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas, isEmpty);
      expect(lote2.cardsPendentes, isEmpty);
    });

    test('T07 mesmo card relido aos 65 s é uma aparição só', () {
      final lote1 = rodar([ev(uber, 0, cardUber()), ev(uber, 65, cardUber())]);
      expect(lote1.retratosOferta, 1);
      expect(lote1.cardsPendentes, hasLength(1));
      final pendente = lote1.cardsPendentes.values.single;
      expect(pendente.quandoMs, em(0).millisecondsSinceEpoch);

      final lote2 = rodar(
        [ev(uber, 70, aceite())],
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas.single.valor, 18.50);
      expect(lote2.tocadas.single.cycleId, pendente.cycleId);
      expect(lote2.retratosOferta, 0);
    });

    test('T08 gêmeo de destino: destino do aceite escolhe o retrato '
        'certo', () {
      final lote1 = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 120, cardUber(destino: 'Barão Geraldo, Campinas - SP')),
      ]);
      expect(lote1.cardsPendentes, hasLength(2));
      final cycleCambui = lote1.cardsPendentes.values
          .singleWhere((c) => c.bairroDestino == 'Cambuí')
          .cycleId;

      final lote2 = rodar(
        [
          ev(uber, 180, aceite(['Destino: Cambuí, Campinas - SP'])),
        ],
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      final corrida = lote2.tocadas.single;
      expect(corrida.valor, 18.50);
      expect(corrida.bairroDestino, 'Cambuí');
      expect(corrida.cycleId, cycleCambui);
    });

    test('T09 andamento forte não confirma card novo nem fecha a '
        'anterior', () {
      final lote1 = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
        ev(uber, 480, andamento()),
      ]);
      expect(lote1.tocadas.single.valor, 18.50);

      final lote2 = rodar([
        ev(
          uber,
          540,
          cardUber(valor: '35,00', destino: 'Barão Geraldo, Campinas - SP'),
        ),
        ev(uber, 600, andamento()),
      ], existentes: lote1.tocadas);
      // Andamento sem identidade não associa ao único aberto
      // (item 4): anterior intacta, card novo pendente.
      expect(lote2.tocadas, isEmpty);
      expect(temFalha(lote2, 'andamento-sem-identidade'), isTrue);
      expect(lote2.cardsPendentes.values.single.valor, 35.00);
    });

    test('T10 placeholder não vence card real e sozinho não inventa '
        'valor', () {
      final r = rodar([
        ev(uber, 0, placeholderUber()),
        ev(uber, 5, ocr(cardUber())),
        ev(uber, 20, aceite()),
      ]);
      expect(r.tocadas.single.valor, 18.50);
      expect(r.tocadas.single.valorLidoDaTela, isTrue);
      expect(temFalha(r, 'placeholder-vs-pontuado'), isTrue);
      expect(r.cardsPendentes, isEmpty);

      final soPlaceholder = rodar([
        ev(uber, 0, placeholderUber()),
        ev(uber, 20, aceite()),
      ]);
      expect(soPlaceholder.tocadas.single.valor, 0);
      expect(soPlaceholder.tocadas.single.valorDoCard, isFalse);
      expect(soPlaceholder.tocadas.single.status, 'rascunho');
    });
  });

  group('OCR: vínculo e retry', () {
    test('T11 mesma captureId relida não duplica e vincula o aceite', () {
      const capture = 'cap-uber-abcdef0123456789abcdef0123456789';
      final lote1 = rodar([
        ev(
          uber,
          0,
          ocr(cardUber(embarque: '', destino: '')),
          captureId: capture,
        ),
        ev(uber, 3, ocr(cardUber()), captureId: capture),
      ]);
      expect(lote1.retratosOferta, 1);
      expect(lote1.cardsPendentes, hasLength(1));
      final pendente = lote1.cardsPendentes.values.single;
      expect(pendente.captureId, capture);
      // Mesma captureId: OCR complementar preenche lacunas do
      // retrato sem criar uma segunda aparição.
      expect(pendente.bairroDestino, 'Cambuí');

      final lote2 = rodar(
        [ev(uber, 20, aceite())],
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas.single.valor, 18.50);
      expect(lote2.tocadas.single.captureId, capture);
      expect(lote2.tocadas.single.cycleId, pendente.cycleId);
    });

    test('T12 retry de OCR: só pula mesma aparição que já rendeu '
        'valor', () {
      bool pula({
        bool assinaturaIgual = true,
        int gapMs = 3500,
        bool rendeu = true,
        bool faseForte = false,
      }) => DetectorOferta.devePularMesmaAparicao(
        assinaturaIgual: assinaturaIgual,
        gapMs: gapMs,
        ultimaCapturaRendeuValor: rendeu,
        houveFaseForteEntreCapturas: faseForte,
      );
      expect(pula(), isTrue);
      expect(pula(rendeu: false), isFalse);
      expect(pula(faseForte: true), isFalse);
      expect(pula(gapMs: 10000), isFalse);
      expect(pula(assinaturaIgual: false), isFalse);

      // Equivalente no pipeline: OCR vazio vira placeholder e o
      // retry com valor casa no aceite, sem herdar o zero.
      final r = rodar([
        ev(uber, 0, ocr(const [])),
        ev(uber, 8, ocr(cardUber())),
        ev(uber, 20, aceite()),
      ]);
      expect(r.tocadas.single.valor, 18.50);
      expect(r.tocadas.single.valorLidoDaTela, isTrue);
    });
  });

  group('mistura, ambiguidade e destino', () {
    test('T13 mistura de lista: provisório marcado, km sem dono '
        'zerado', () {
      final tela = lista99(valores: const ['14,00', '22,00']);
      final leitura = interpretarTela(app99, tela, quando: em(0));
      expect(leitura!.cardAmbiguo, isTrue);
      expect(leitura.valoresCandidatos, [14.00, 22.00]);
      expect(leitura.kmIda + leitura.kmDestino, 0);

      final r = rodar([ev(app99, 0, tela), ev(app99, 30, aceite())]);
      final corrida = r.tocadas.single;
      expect(corrida.valor, 14.00);
      expect(corrida.reajusteAConfirmar, isTrue);
      expect(corrida.valorAmbiguo, isTrue);
      expect(corrida.kmDestino, 0);
      expect(corrida.valorConfirmado, 0);
    });

    test('T14 extração ambígua: valor casa marcado, km/tempo não '
        'ganham dono', () {
      final tela = <String>[
        'Nova corrida',
        '99Pop',
        'R\$ 20,00',
        '2,0 km',
        '8,0 km',
        '30,0 km',
        '5 min',
        '15 min',
        'Aceitar',
      ];
      final leitura = interpretarTela(app99, tela, quando: em(0));
      expect(leitura!.extracaoAmbigua, isTrue);
      expect(leitura.kmIda + leitura.kmDestino, 0);
      expect(leitura.tempoMin + leitura.tempoIdaMin, 0);

      final r = rodar([ev(app99, 0, tela), ev(app99, 30, aceite())]);
      final corrida = r.tocadas.single;
      expect(corrida.valor, 20.00);
      expect(corrida.reajusteAConfirmar, isTrue);
      expect(corrida.reajusteMotivo, 'extracao-ambigua');
      expect(corrida.kmDestino, 0);
      expect(corrida.valorConfirmado, 0);
    });

    test('T15 destino em conflito derruba abaixo do piso: ambíguo', () {
      final r = rodar([
        ev(
          uber,
          0,
          cardUber(
            categoria: 'Comfort',
            valor: '30,00',
            destino: 'Barão Geraldo, Campinas - SP',
            extras: const ['★ 4,70'],
          ),
        ),
        ev(
          uber,
          60,
          aceite(['UberX', '★ 4,90', 'Destino: Cambuí, Campinas - SP']),
        ),
      ]);
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorDoCard, isFalse);
      expect(temFalha(r, 'aceite-ambiguo'), isTrue);
      expect(r.cardsPendentes, hasLength(1));
      // Abaixo do piso o candidato não era viável: sem tombstone
      // de ambiguidade (esse é só para viável recusado por
      // margem, T04/T19) e o retrato segue na fila.
      expect(r.tombstones.any((t) => t.decisao == 'ambiguo'), isFalse);
    });
  });

  group('agendada falsa e real', () {
    test('T16 botão Aceitar com valor sozinho não é agendada', () {
      final tela = <String>[
        'UberX',
        '4 min (1,2 km)',
        '12 min (6,0 km)',
        'Aceitar • R\$ 32,50',
      ];
      final leitura = interpretarTela(uber, tela, quando: em(0));
      expect(leitura!.agendada, isFalse);
      // Um Aceitar não prova exclusiva (item 2).
      expect(leitura.tipoOferta, 'desconhecida');
      expect(leitura.exclusivaProvada, isFalse);
      expect(leitura.valor, 32.50);

      final r = rodar([ev(uber, 0, tela), ev(uber, 30, aceite())]);
      expect(r.tocadas.single.status, 'rascunho');
      expect(r.tocadas.single.agendada, isFalse);
      expect(r.tocadas.single.valor, 32.50);
    });

    test('T17 agendada real só confirma ganho no embarque e no '
        'final', () {
      final lote1 = rodar([
        ev(uber, 0, agendadaReal()),
        ev(uber, 60, const ['Reserva aceita', 'Amanhã 6:40']),
      ]);
      final agendada = lote1.tocadas.single;
      expect(agendada.status, 'agendada');
      expect(agendada.valor, 120.00);
      expect(agendada.valorConfirmado, 0);
      expect(
        deveAvisarAnotada(antes: null, depois: agendada, agora: em(60)),
        isFalse,
      );

      // Amanhã 06:42 = t0 + 18h42; final 07:35 = +53 min.
      final lote2 = rodar([
        ev(uber, 67320, const [
          'Encontro com [nome]',
          'Destino: Cambuí, Campinas - SP',
        ]),
        ev(uber, 70500, const ['Última viagem de Comfort R\$ 120,00']),
      ], existentes: lote1.tocadas);
      final corrida = lote2.tocadas.single;
      expect(corrida.id, agendada.id);
      expect(corrida.cycleId, agendada.cycleId);
      expect(corrida.status, 'fechada');
      expect(corrida.valor, 120.00);
      expect(corrida.valorConfirmado, 120.00);
      expect(corrida.reajusteAConfirmar, isFalse);
    });
  });

  group('cycleId', () {
    test('T18 cycleIds únicos entre apps com o mesmo valor/km', () {
      final r = rodar([
        ev(uber, 0, cardUber()),
        ev(app99, 0, lista99(valores: const ['18,50'])),
        ev(uber, 30, aceite()),
        ev(app99, 40, aceite()),
      ]);
      expect(r.tocadas, hasLength(2));
      final cycleIds = r.tocadas.map((c) => c.cycleId).toSet();
      final captureIds = r.tocadas.map((c) => c.captureId).toSet();
      expect(cycleIds, hasLength(2));
      expect(captureIds, hasLength(2));
      for (final id in cycleIds) {
        expect(idAltaEntropiaValido(id), isTrue, reason: id);
      }
      expect(r.tocadas.map((c) => c.valor).toSet(), {18.50});
    });

    test('T19 aceite ambíguo não herda cycleId de nenhum candidato', () {
      final r = rodar([
        ev(app99, 0, lista99(valores: const ['20,00'])),
        ev(
          app99,
          120,
          lista99(
            valores: const ['35,00'],
            destino: 'Barão Geraldo, Campinas - SP',
          ),
        ),
        ev(app99, 180, aceite()),
      ]);
      final corrida = r.tocadas.single;
      expect(corrida.valor, 0);
      final cycleCandidatos = r.cardsPendentes.values
          .map((c) => c.cycleId)
          .toSet();
      expect(cycleCandidatos, hasLength(2));
      expect(cycleCandidatos.contains(corrida.cycleId), isFalse);
      expect(idAltaEntropiaValido(corrida.cycleId), isTrue);
      expect(temFalha(r, 'aceite-ambiguo'), isTrue);
      expect(
        r.tombstones
            .where((t) => t.decisao == 'ambiguo')
            .map((t) => t.cycleId)
            .toSet(),
        cycleCandidatos,
      );
    });
  });

  group('reprocesso, restart e tombstone', () {
    test('T20 reprocessar lote consumido não duplica nem ressuscita', () {
      final eventos = [ev(uber, 0, cardUber()), ev(uber, 20, aceite())];
      final lote1 = rodar(eventos);
      final lote2 = rodar(
        eventos,
        existentes: lote1.tocadas,
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas.map((c) => c.id).toSet(), {lote1.tocadas.single.id});
      expect(lote2.tocadas.single.valor, 18.50);
      expect(lote2.retratosOferta, 0);
      expect(lote2.cardsPendentes, isEmpty);
      expect(temFalha(lote2, 'retroativo-tombstone'), isTrue);
    });

    test('T21 restart por JSON: pendente casa e consumido não volta', () {
      // Pendente vivo atravessa o restart com o mesmo cycleId.
      final lote1 = rodar([ev(uber, 0, cardUber())]);
      final pendente = lote1.cardsPendentes.values.single;
      final cardsJson =
          jsonDecode(
                jsonEncode({
                  for (final e in lote1.cardsPendentes.entries)
                    e.key: e.value.toJson(),
                }),
              )
              as Map<String, dynamic>;
      final cardsRestaurados = {
        for (final e in cardsJson.entries)
          e.key: CardPendente.fromJson(e.value as Map<String, dynamic>),
      };
      final lote2 = rodar([ev(uber, 20, aceite())], cards: cardsRestaurados);
      expect(lote2.tocadas.single.valor, 18.50);
      expect(lote2.tocadas.single.cycleId, pendente.cycleId);

      // Consumido atravessa o restart como tombstone e barra a
      // releitura do mesmo card.
      final consumido = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
      ]);
      final corridasRestauradas = [
        for (final c in consumido.tocadas)
          Corrida.fromJson(
            jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
          ),
      ];
      final tombstonesRestaurados = [
        for (final t in consumido.tombstones)
          TombstoneDecisao.fromJson(
            jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>,
          ),
      ];
      final lote3 = rodar(
        [ev(uber, 0, cardUber())],
        existentes: corridasRestauradas,
        tombstones: tombstonesRestaurados,
      );
      expect(lote3.tocadas, isEmpty);
      expect(lote3.cardsPendentes, isEmpty);
      expect(lote3.retratosOferta, 0);
      expect(temFalha(lote3, 'retroativo-tombstone'), isTrue);
    });

    test('T22 valor recusado por ambiguidade não volta retroativo', () {
      final lote1 = rodar([
        ev(app99, 0, lista99(valores: const ['20,00'])),
        ev(
          app99,
          120,
          lista99(
            valores: const ['35,00'],
            destino: 'Barão Geraldo, Campinas - SP',
          ),
        ),
        ev(app99, 180, aceite()),
      ]);
      expect(lote1.tocadas.single.valor, 0);

      // OCR/releitura de um dos candidatos depois do aceite
      // ambíguo: tombstone barra, corrida segue sem valor.
      final lote2 = rodar(
        [
          ev(app99, 240, lista99(valores: const ['20,00'])),
        ],
        existentes: lote1.tocadas,
        cards: lote1.cardsPendentes,
        tombstones: lote1.tombstones,
      );
      expect(lote2.tocadas, isEmpty);
      expect(lote2.retratosOferta, 0);
      expect(lote2.cardsPendentes, hasLength(2));
      expect(temFalha(lote2, 'retroativo-tombstone'), isTrue);
      expect(lote1.tocadas.single.valor, 0);
    });
  });

  group('notificação', () {
    test('T23 decisão de aviso: encadeada avisa, repetido suprime, '
        'fim silencia', () {
      // Aceite com card compatível e sem corrida aberta: avisa.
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
      // Mesmo card já consumido por aceite anterior: suprime.
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: 200000,
          aceiteMs: 200000,
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: 90000,
          aceiteAnteriorMs: 150000,
        ),
        DecisaoAvisoAnotada.suprimir,
      );
      // Encadeada com card novo posterior ao aceite anterior.
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: 200000,
          aceiteMs: 200000,
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: 190000,
          aceiteAnteriorMs: 150000,
        ),
        DecisaoAvisoAnotada.avisar,
      );
      expect(
        decidirAvisoAnotada(fase: 'encerrada', quandoMs: 200000),
        DecisaoAvisoAnotada.silenciosa,
      );
      expect(
        decidirAvisoAnotada(fase: 'oferta', quandoMs: 200000),
        DecisaoAvisoAnotada.silenciosa,
      );

      // Frescor e correção 0→valor no espelho Dart.
      final semValor = rodar([
        ev(
          uber,
          0,
          aceite(['UberX', 'Centro, Campinas - SP', 'Cambuí, Campinas - SP']),
        ),
      ]).tocadas.single;
      final comValor = rodar(
        [ev(uber, 30, ocr(cardUber()))],
        existentes: [semValor],
      ).tocadas.single;
      expect(
        deveAvisarAnotada(antes: semValor, depois: comValor, agora: em(40)),
        isTrue,
      );
      expect(
        deveAvisarAnotada(antes: null, depois: comValor, agora: em(3600)),
        isFalse,
      );
      final fechada = rodar(
        [
          ev(uber, 900, const ['Você ganhou', 'R\$ 18,50']),
        ],
        existentes: [comValor],
      ).tocadas.single;
      expect(fechada.status, 'fechada');
      expect(
        deveAvisarAnotada(antes: comValor, depois: fechada, agora: em(910)),
        isFalse,
      );
    });

    test('T24 texto do aviso traz valor/km/R\$/km e destino, sem '
        'sensível', () {
      final corrida = rodar([
        ev(uber, 0, cardUber()),
        ev(uber, 20, aceite()),
      ]).tocadas.single;
      final texto = textoCorridaAnotada(corrida);
      expect(texto, contains('R\$ 18,50'));
      expect(texto, contains('7,2 km'));
      expect(texto, contains('R\$ 2,57/km'));
      expect(texto, contains('Cambuí'));
      expect(texto, isNot(contains('Maria')));
      expect(texto, isNot(contains('Rua')));

      final semValor = rodar([ev(uber, 0, aceite())]).tocadas.single;
      final textoSemValor = textoCorridaAnotada(semValor);
      expect(textoSemValor, contains('valor do card não capturado'));
      expect(textoSemValor, isNot(contains('ao encerrar')));

      final linha = linhaUltimaCorrida(corrida, em(60));
      expect(linha.length, lessThanOrEqualTo(48));
      expect(linha, contains('R\$ 18,50'));
    });
  });

  group('imagem e truncamento do pacote de feedback', () {
    test('T25 imagem que cabe entra inteira; a que não cabe é '
        'declarada fora', () {
      final imagem = 'A' * 4000;
      final pacote = montarPacoteFeedbackCompleto(
        pacoteBase: 'diagnóstico base',
        depuradorLigado: false,
        logDepurador: '',
        imagemBase64: imagem,
        limite: 6000,
      );
      expect(pacote, contains(imagem));
      expect(pacote.length, lessThanOrEqualTo(6000));
      final manifesto = montarManifestoFeedback(
        versaoApp: '1.84.0',
        versaoCodigo: 90,
        agora: em(0),
        comImagem: true,
      );
      expect(manifesto, contains('"comImagemOcr":true'));

      final grande = 'B' * 7000;
      final semImagem = montarPacoteFeedbackCompleto(
        pacoteBase: 'diagnóstico base',
        depuradorLigado: false,
        logDepurador: '',
        imagemBase64: grande,
        limite: 6000,
      );
      expect(semImagem, contains('NÃO coube'));
      // Base64 nunca é cortado no meio.
      expect(semImagem, isNot(contains('B' * 100)));
      expect(semImagem.length, lessThanOrEqualTo(6000));
    });

    test('T26 truncamento declarado: depurador pela cauda e base '
        'com tamanho', () {
      final log = 'INICIO-ANTIGO${'x' * 5000}FIM-RECENTE';
      final pacote = montarPacoteFeedbackCompleto(
        pacoteBase: 'base',
        depuradorLigado: true,
        logDepurador: log,
        limite: 2000,
      );
      expect(pacote, contains('Dump truncado pela cauda'));
      expect(pacote, contains('FIM-RECENTE'));
      expect(pacote, isNot(contains('INICIO-ANTIGO')));
      expect(pacote.length, lessThanOrEqualTo(2000));

      final baseGigante = montarPacoteFeedbackCompleto(
        pacoteBase: 'y' * 5000,
        depuradorLigado: false,
        logDepurador: '',
        imagemBase64: 'QUJD',
        limite: 2000,
      );
      expect(baseGigante, contains('Diagnóstico truncado'));
      expect(baseGigante, contains('QUJD'));
      expect(baseGigante.length, lessThanOrEqualTo(2000));
    });
  });

  group('privacidade', () {
    test('T27 nome, rua e nota não persistem em registro, log nem '
        'tombstone', () {
      final r = rodar([
        ev(
          uber,
          0,
          cardUber(
            categoria: 'Comfort',
            valor: '30,00',
            ida: '4 min (1,5 km)',
            viagem: '16 min (13,5 km)',
            embarque: 'Embarque: Rua das Flores, 123 - Centro, Campinas - SP',
            destino: 'Destino: Avenida Paulista, 1000 - Cambuí, Campinas - SP',
            extras: const ['Maria Silva', '★ 4,87 (123)'],
          ),
        ),
        ev(uber, 20, aceite(['Encontro com Maria Silva'])),
      ]);
      final corrida = r.tocadas.single;
      expect(corrida.valor, 30.00);
      expect(corrida.bairroEmbarque, 'Centro');
      expect(corrida.bairroDestino, 'Cambuí');

      final blob = [
        jsonEncode(corrida.toJson()),
        r.avisos.join('\n'),
        r.divergencias.join('\n'),
        r.falhas.map((f) => f.linha(90)).join('\n'),
        jsonEncode([for (final t in r.tombstones) t.toJson()]),
        jsonEncode([for (final c in r.cardsPendentes.values) c.toJson()]),
      ].join('\n');
      expect(blob, isNot(contains('Maria')));
      expect(blob, isNot(contains('Flores')));
      expect(blob, isNot(contains('Paulista')));
      expect(blob, isNot(contains('4,87')));
      expect(blob, isNot(contains('4.87')));
      expect(blob, contains('Cambuí'));
    });

    test('T28 máscara de saída corta nome/rua e preserva sinal', () {
      expect(mascararLinha('Maria Silva'), '[nome oculto]');
      expect(mascararLinha('Rua das Flores, 123'), '[endereco oculto]');
      expect(mascararLinha('Encontro com Maria Silva'), 'Encontro com [nome]');
      expect(mascararLinha('Destino de Maria Silva'), 'Destino de [nome]');
      expect(
        mascararLinha('Rua das Flores, 123 • R\$ 20,00 • 5,0 km'),
        isNot(contains('Flores')),
      );
      expect(mascararLinha('Centro, Campinas - SP'), 'Centro, Campinas - SP');
      expect(mascararLinha('R\$ 20,00 • 5,0 km'), 'R\$ 20,00 • 5,0 km');
    });
  });

  group('plausibilidade e expiração', () {
    test('T29 OCR: banner de campanha não vira valor e absurdo não '
        'inventa', () {
      final telaBanner = <String>[
        'Opções de corridas',
        'Valores garantidos da campanha R\$ 100',
        '99Pop',
        'R\$ 19,32',
        '3 min (1,0 km)',
        '14 min (7,5 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Escolher',
      ];
      final leitura = interpretarTela(app99, ocr(telaBanner), quando: em(0));
      expect(leitura!.valor, 19.32);
      expect(leitura.valoresCandidatos, [19.32]);

      final r = rodar([ev(app99, 0, ocr(telaBanner)), ev(app99, 30, aceite())]);
      expect(r.tocadas.single.valor, 19.32);
      expect(r.tocadas.single.valorLidoDaTela, isTrue);

      final telaAbsurda = ocr(cardUber(categoria: '99Pop', valor: '999,00'));
      final leituraAbsurda = interpretarTela(app99, telaAbsurda, quando: em(0));
      expect(leituraAbsurda!.fase, FaseCorrida.oferta);
      expect(leituraAbsurda.valor, 0);
      final r2 = rodar([ev(app99, 0, telaAbsurda), ev(app99, 30, aceite())]);
      expect(r2.tocadas.single.valor, 0);
      expect(r2.tocadas.single.valorDoCard, isFalse);
    });

    test('T30 expirado barra reprocesso e reoferta posterior volta '
        'como nova', () {
      final lote1 = rodar([ev(uber, 0, cardUber()), ev(uber, 1860, espera())]);
      expect(lote1.tocadas, isEmpty);
      expect(lote1.ofertasExpiradas, 1);
      expect(lote1.cardsPendentes, isEmpty);
      final expirado = lote1.tombstones.singleWhere(
        (t) => t.decisao == 'expirado',
      );

      // Dentro da validade do tombstone, reler o mesmo card é
      // reprocesso do lote, não oferta nova.
      final lote2 = rodar([
        ev(uber, 1920, cardUber()),
      ], tombstones: lote1.tombstones);
      expect(lote2.tocadas, isEmpty);
      expect(lote2.cardsPendentes, isEmpty);
      expect(lote2.retratosOferta, 0);
      expect(temFalha(lote2, 'retroativo-tombstone'), isTrue);

      // Depois da validade, card idêntico reofertado é oferta
      // nova, com cycleId novo.
      final lote3 = rodar([
        ev(uber, 2820, cardUber()),
      ], tombstones: lote2.tombstones);
      expect(lote3.retratosOferta, 1);
      expect(lote3.cardsPendentes.values.single.valor, 18.50);
      expect(
        lote3.cardsPendentes.values.single.cycleId,
        isNot(expirado.cycleId),
      );
    });
  });
}
