import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Feedback id 13 (31/12/2026, Marcus, v91): Uber Comfort
/// 11:51, R$ 36,18, 21,12 km, Jardim Sao Bento -> Jardim
/// Nova Europa. O Controle fragmentou em dois registros
/// R$ 0 aguardando valor: 11:52, 4,1 km/11 min, só embarque;
/// 11:55, 21,3 km/25 min, dois bairros. Causa provada por
/// reprodução (analise-feedback-13-20261231.md): aceite sem
/// card criou o fragmento, o card sem valor pousou depois e
/// o aceite forte confirmou o retrato como corrida nova —
/// identidade card x alvo exigia captureId igual ou valor
/// > 0 igual, e valor 0 dos dois lados era "sem identidade".
///
/// Matriz T13-1..5 de ENTRADA BRUTA: toda tela é só
/// List<String> como a árvore/OCR entregaria; quem classifica
/// é o parser, quem casa é o pipeline, e as corridas
/// existentes de cada lote são saída do lote anterior.
/// Limitações: pacote do feedback não aberto (painel
/// Supabase), OCR real e rua não provados por esta matriz.
void main() {
  const uber = 'com.ubercab.driver';
  DateTime h(int hh, int mm, [int ss = 0]) => DateTime(2026, 12, 31, hh, mm, ss);

  EventoLeitura ev(
    DateTime quando,
    List<String> textos, {
    String captureId = '',
  }) => EventoLeitura(
    quando: quando,
    pacote: uber,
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

  // Tela de aceite sem card: só o trecho até o passageiro.
  List<String> fragmentoAceita() => [
    'A caminho do passageiro',
    '11 min (4,1 km)',
    'Jardim Sao Bento, Campinas - SP',
  ];

  // Card Comfort da mesma corrida, com ou sem o valor lido.
  List<String> cardComfort({String valor = ''}) => [
    'Comfort',
    if (valor.isNotEmpty) 'R\$ $valor',
    '11 min (4,1 km)',
    '25 min (21,3 km)',
    'Jardim Sao Bento, Campinas - SP',
    'Jardim Nova Europa, Campinas - SP',
    'Aceitar',
  ];

  List<String> aceiteForte() => ['Corrida aceita'];

  bool temFalha(ResultadoProcessamento r, String motivo) =>
      r.falhas.any((f) => f.motivo == motivo);

  test('T13-1 fragmento + card sem valor + aceite forte: um registro só', () {
    final lote1 = rodar([ev(h(11, 52), fragmentoAceita())]);
    final fragmento = lote1.tocadas.single;
    expect(fragmento.valor, 0);
    expect(fragmento.kmIda, 4.1);
    expect(fragmento.kmDestino, 0);
    expect(fragmento.bairroEmbarque, 'Jardim Sao Bento');
    expect(fragmento.bairroDestino, isEmpty);

    // Card sem valor pousa depois do fragmento; o aceite
    // forte de 3 min depois confirma o retrato NO fragmento.
    final lote2 = rodar(
      [ev(h(11, 53), cardComfort()), ev(h(11, 55), aceiteForte())],
      existentes: lote1.tocadas,
      cards: lote1.cardsPendentes,
      tombstones: lote1.tombstones,
    );
    final corrida = lote2.tocadas.single;
    expect(corrida.id, fragmento.id);
    expect(corrida.inicioMs, fragmento.inicioMs);
    expect(corrida.valor, 0);
    expect(corrida.status, 'rascunho');
    expect(corrida.confirmado, isFalse);
    expect(corrida.categoria, 'Comfort');
    expect(corrida.kmIda, 4.1);
    expect(corrida.kmDestino, 21.3);
    expect(corrida.tempoIdaMin, 11);
    expect(corrida.tempoMin, 25);
    expect(corrida.bairroEmbarque, 'Jardim Sao Bento');
    expect(corrida.bairroDestino, 'Jardim Nova Europa');
    expect(temFalha(lote2, 'fragmento-fundido-card'), isTrue);
  });

  test('T13-2 fragmento + card com valor + aceite forte: valor do card', () {
    final lote1 = rodar([ev(h(11, 52), fragmentoAceita())]);
    final fragmento = lote1.tocadas.single;

    // Card com valor 2 min depois do fragmento: fora da
    // janela retroativa de 60 s, entra na fila e o aceite
    // forte funde o retrato no fragmento.
    final lote2 = rodar(
      [
        ev(h(11, 54), cardComfort(valor: '36,18')),
        ev(h(11, 55), aceiteForte()),
      ],
      existentes: lote1.tocadas,
      cards: lote1.cardsPendentes,
      tombstones: lote1.tombstones,
    );
    final corrida = lote2.tocadas.single;
    expect(corrida.id, fragmento.id);
    expect(corrida.inicioMs, fragmento.inicioMs);
    expect(corrida.valor, 36.18);
    expect(corrida.valorDoCard, isTrue);
    expect(corrida.reajusteAConfirmar, isFalse);
    expect(corrida.kmIda, 4.1);
    expect(corrida.kmDestino, 21.3);
    expect(corrida.bairroDestino, 'Jardim Nova Europa');
  });

  test('T13-3 card de outra corrida não funde; encerrada prefere a viagem', () {
    final lote1 = rodar([ev(h(11, 52), fragmentoAceita())]);
    final fragmento = lote1.tocadas.single;

    // Mesmo kmIda, embarque diferente: encadeada real. O
    // fragmento fecha pendente-valor e nasce o registro novo.
    final lote2 = rodar(
      [
        ev(h(11, 53), [
          'Comfort',
          '11 min (4,1 km)',
          '25 min (21,3 km)',
          'Centro, Campinas - SP',
          'Cambuí, Campinas - SP',
          'Aceitar',
        ]),
        ev(h(11, 55), aceiteForte()),
      ],
      existentes: lote1.tocadas,
      cards: lote1.cardsPendentes,
      tombstones: lote1.tombstones,
    );
    expect(lote2.tocadas, hasLength(2));
    final fechado = lote2.tocadas.firstWhere((c) => c.id == fragmento.id);
    expect(fechado.status, 'pendente-valor');
    expect(fechado.valor, 0);
    final principal = lote2.tocadas.firstWhere((c) => c.id != fragmento.id);
    expect(principal.bairroEmbarque, 'Centro');
    expect(principal.bairroDestino, 'Cambuí');
    expect(principal.kmDestino, 21.3);
    expect(temFalha(lote2, 'fragmento-fundido-card'), isFalse);

    // Principal encerra sem valor: vira pendente-valor.
    final lote3 = rodar(
      [ev(h(12, 20), ['Como foi a viagem?'])],
      existentes: lote2.tocadas,
      cards: lote2.cardsPendentes,
      tombstones: lote2.tombstones,
    );
    final principalPendente = lote3.tocadas.single;
    expect(principalPendente.id, principal.id);
    expect(principalPendente.status, 'pendente-valor');

    // Um fragmento novo, mais recente no relógio, também
    // fica pendente-valor ao lado do principal.
    final existentes4 = [
      for (final c in lote2.tocadas)
        c.id == principal.id ? principalPendente : c,
    ];
    final lote4 = rodar(
      [
        ev(h(12, 24), [
          'A caminho do passageiro',
          '5 min (2,0 km)',
          'Centro, Campinas - SP',
        ]),
        ev(h(12, 25), ['Como foi a viagem?']),
      ],
      existentes: existentes4,
      cards: lote3.cardsPendentes,
      tombstones: lote3.tombstones,
    );
    final fragmentoNovo = lote4.tocadas.single;
    expect(fragmentoNovo.status, 'pendente-valor');
    expect(fragmentoNovo.kmDestino, 0);

    // Encerrada com valor e destino da viagem fecha o
    // registro com destino/km, não o fragmento mais próximo.
    final lote5 = rodar(
      [
        ev(h(12, 26), ['Você ganhou R\$ 36,18', 'Cambuí, Campinas - SP']),
      ],
      existentes: [...existentes4, fragmentoNovo],
      cards: lote4.cardsPendentes,
      tombstones: lote4.tombstones,
    );
    final fechada = lote5.tocadas.single;
    expect(fechada.id, principal.id);
    expect(fechada.valor, 36.18);
    expect(fechada.status, 'fechada');
    expect(fechada.kmDestino, 21.3);
  });

  test('T13-4 OCR tardio mesmo captureId completa sem duplicar', () {
    const captura = 'cap-t13-0123456789abcdef0123456789abcdef';
    final lote1 = rodar([
      ev(h(11, 51), cardComfort(), captureId: captura),
      ev(h(11, 51, 30), aceiteForte()),
    ]);
    final semValor = lote1.tocadas.single;
    expect(semValor.valor, 0);
    expect(semValor.captureId, captura);
    expect(semValor.kmDestino, 21.3);

    // Encerra sem valor: pendente-valor fora do bruto.
    final lote2 = rodar(
      [ev(h(12, 20), ['Como foi a viagem?'])],
      existentes: lote1.tocadas,
      cards: lote1.cardsPendentes,
      tombstones: lote1.tombstones,
    );
    final pendente = lote2.tocadas.single;
    expect(pendente.id, semValor.id);
    expect(pendente.status, 'pendente-valor');
    expect(pendente.valor, 0);

    // OCR complementar da MESMA captura pousa em lote
    // separado, depois da confirmação e do encerramento:
    // completa o valor no mesmo registro e fecha.
    final lote3 = rodar(
      [
        ev(h(12, 21), [
          'Valor lido da tela',
          ...cardComfort(valor: '36,18'),
        ], captureId: captura),
      ],
      existentes: lote2.tocadas,
      cards: lote2.cardsPendentes,
      tombstones: lote2.tombstones,
    );
    final completada = lote3.tocadas.single;
    expect(completada.id, semValor.id);
    expect(completada.valor, 36.18);
    expect(completada.valorDoCard, isTrue);
    expect(completada.status, 'fechada');
    expect(completada.kmDestino, 21.3);

    // OCR divergente da mesma captura não sobrescreve o
    // valor já completado: mantém e marca conferir.
    final lote4 = rodar(
      [
        ev(h(12, 22), [
          'Valor lido da tela',
          ...cardComfort(valor: '40,00'),
        ], captureId: captura),
      ],
      existentes: lote3.tocadas,
      cards: lote3.cardsPendentes,
      tombstones: lote3.tombstones,
    );
    final mantida = lote4.tocadas.single;
    expect(mantida.id, semValor.id);
    expect(mantida.valor, 36.18);
    expect(mantida.reajusteAConfirmar, isTrue);
  });

  test('T13-5 sem card: andamento completa km e encerrada fecha a viagem', () {
    final lote1 = rodar([
      ev(h(11, 52), [
        'A caminho do passageiro',
        'Comfort',
        '11 min (4,1 km)',
        'Jardim Sao Bento, Campinas - SP',
      ]),
    ]);
    final fragmento = lote1.tocadas.single;
    expect(fragmento.valor, 0);
    expect(fragmento.categoria, 'Comfort');
    expect(fragmento.kmIda, 4.1);
    expect(fragmento.kmDestino, 0);

    // Andamento em lote separado, mesma categoria, traz o
    // destino e o km da viagem: completa o fragmento (só
    // km/destino/tempo, nunca valor).
    final lote2 = rodar(
      [
        ev(h(12, 4), [
          'A caminho do destino',
          'Comfort',
          '25 min (21,3 km)',
          'Jardim Nova Europa, Campinas - SP',
        ]),
      ],
      existentes: lote1.tocadas,
      cards: lote1.cardsPendentes,
      tombstones: lote1.tombstones,
    );
    final completado = lote2.tocadas.single;
    expect(completado.id, fragmento.id);
    expect(completado.valor, 0);
    expect(completado.kmIda, 4.1);
    expect(completado.kmDestino, 21.3);
    expect(completado.bairroDestino, 'Jardim Nova Europa');
    expect(temFalha(lote2, 'andamento-completou-fragmento'), isTrue);

    // Encerrada com valor fecha com o km da viagem, não só
    // o trecho de embarque.
    final lote3 = rodar(
      [
        ev(h(12, 29), [
          'Você ganhou R\$ 36,18',
          'Jardim Nova Europa, Campinas - SP',
        ]),
      ],
      existentes: lote2.tocadas,
      cards: lote2.cardsPendentes,
      tombstones: lote2.tombstones,
    );
    final fechada = lote3.tocadas.single;
    expect(fechada.id, fragmento.id);
    expect(fechada.valor, 36.18);
    expect(fechada.status, 'fechada');
    expect(fechada.kmIda, 4.1);
    expect(fechada.kmDestino, 21.3);
    expect(fechada.kmTotal, closeTo(25.4, 0.001));
  });
}
