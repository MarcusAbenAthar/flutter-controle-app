import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

// v40 — regra do Marcus (24/12): valor e todas as informações
// vêm sempre no primeiro card; pós-corrida só pra ver o tempo.
// Card pendente só vira corrida com aceite/fase seguinte.
void main() {
  const pacote99 = 'com.app99.driver';
  const pacoteUber = 'com.ubercab.driver';
  final t0 = DateTime(2026, 12, 24, 15, 10);

  EventoLeitura ev(DateTime quando, String pacote, List<String> textos) =>
      EventoLeitura(quando: quando, pacote: pacote, textos: textos);

  List<String> card99() => [
        'Nova solicitação',
        '99Pop',
        'R\$ 18,40',
        '2,5 km',
        '8 min',
        '7,3 km',
        '18 min',
        'Jardim Amanda, Hortolândia - SP',
        'Taquaral, Campinas - SP',
        'Aceitar',
        'Recusar',
      ];

  group('primeiro card', () {
    test('card sozinho não registra, fica pendente', () {
      final r = processarEventosLeituraDetalhado(
          existentes: const [], eventos: [ev(t0, pacote99, card99())]);
      expect(r.tocadas, isEmpty);
      expect(r.cardsPendentes.values.where((c) => c.app == '99').firstOrNull?.valor, closeTo(18.40, 0.001));
      expect(r.cardsPendentes.values.where((c) => c.app == '99').firstOrNull?.kmDestino, closeTo(7.3, 0.001));
      expect(r.cardsPendentes.values.where((c) => c.app == '99').firstOrNull?.bairroDestino, 'Taquaral');
    });

    test('aceite confirma: nasce com valor/km/tempo/destino do card',
        () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
      ]);
      expect(r.tocadas, hasLength(1));
      final c = r.tocadas.single;
      expect(c.status, 'rascunho');
      expect(c.valor, closeTo(18.40, 0.001));
      expect(c.valorDoCard, isTrue);
      expect(c.kmIda, closeTo(2.5, 0.001));
      expect(c.kmDestino, closeTo(7.3, 0.001));
      expect(c.tempoMin, 18);
      expect(c.bairroDestino, 'Taquaral');
      expect(c.cidadeDestino, 'Campinas');
      expect(r.valoresDoCard, 1);
      expect(r.cardsPendentes, isEmpty);
    });

    test('oferta recusada/expirada: espera descarta o card', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(minutes: 1)), pacote99, [
          'Preferências de solicitações',
          'Definir meu destino',
          'Status da solicitação',
        ]),
        // Aceite tardio sem card: nasce sem valor do card.
        ev(t0.add(const Duration(minutes: 3)), pacote99,
            ['Corrida aceita', '99Pop', '1,0 km', '4 min']),
      ]);
      expect(r.tocadas, hasLength(1));
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorDoCard, isFalse);
      expect(r.valoresDoCard, 0);
    });

    test('card velho não confirma', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(minutes: 30)), pacote99,
            ['Corrida aceita', '99Pop', '1,0 km', '4 min']),
      ]);
      expect(r.tocadas.single.valor, 0);
      expect(r.tocadas.single.valorDoCard, isFalse);
    });

    test('overlay fraco NÃO confirma card sem alvo (reauditoria v90)', () {
      // Andamento alvo null nunca confirma: overlay fraco pode
      // ser da corrida anterior e o card, recusado. Card fica
      // pendente; nenhum valor nasce do sinal fraco.
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(minutes: 4)), pacote99,
            ['32', 'km/h', 'Gravando']),
      ]);
      expect(r.tocadas, isEmpty);
      expect(r.cardsPendentes.values.single.valor, closeTo(18.40, 0.001));
    });
  });

  group('pós-corrida só tempo', () {
    test('encerrada ajusta tempo/fim, valor do card permanece', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacoteUber, [
          'Viagem encontrada',
          'Comfort',
          'R\$ 27,50',
          '2,0 km',
          '6 min',
          '9,0 km',
          '20 min',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
          'Aceitar',
          'Recusar',
        ]),
        ev(t0.add(const Duration(seconds: 15)), pacoteUber,
            ['A caminho do passageiro']),
        ev(t0.add(const Duration(minutes: 26)), pacoteUber,
            ['Como foi a viagem?', '24 min']),
      ]);
      final c = r.tocadas.single;
      expect(c.status, 'fechada');
      expect(c.valor, closeTo(27.50, 0.001));
      expect(c.tempoMin, 24);
      expect(c.duracao, const Duration(minutes: 25, seconds: 45));
      expect(r.divergencias, isEmpty);
    });

    test('valor final divergente vence e vai pro log mascarado', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
        ev(t0.add(const Duration(minutes: 22)), pacote99,
            ['Corrida finalizada', 'Você ganhou', 'R\$ 21,10', '21 min']),
      ]);
      final c = r.tocadas.single;
      expect(c.valor, closeTo(21.10, 0.001));
      expect(c.tempoMin, 21);
      expect(r.divergencias, hasLength(1));
      expect(r.divergencias.single, contains('divergiu do card'));
      expect(r.divergencias.single, contains('99'));
    });

    test('só a encerrada confirma card: início é o do card', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(minutes: 20)), pacote99,
            ['Corrida finalizada', '19 min']),
      ]);
      final c = r.tocadas.single;
      expect(c.status, 'fechada');
      expect(c.valor, closeTo(18.40, 0.001));
      expect(c.inicioMs, t0.millisecondsSinceEpoch);
      expect(c.duracao, const Duration(minutes: 20));
    });
  });

  group('multi-parada e simultâneo', () {
    test('multi-parada é uma corrida só, paradas do card', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacoteUber, [
          'Nova solicitação',
          'UberX',
          'R\$ 34,00',
          '1,5 km',
          '5 min',
          '12,0 km',
          '30 min',
          '2 paradas',
          'Centro, Campinas - SP',
          'Barão Geraldo, Campinas - SP',
          'Aceitar',
          'Recusar',
        ]),
        ev(t0.add(const Duration(seconds: 10)), pacoteUber,
            ['A caminho do passageiro']),
        ev(t0.add(const Duration(minutes: 15)), pacoteUber,
            ['Parada 1 de 2', 'A caminho do destino']),
        ev(t0.add(const Duration(minutes: 33)), pacoteUber,
            ['Como foi a viagem?', '32 min']),
      ]);
      expect(r.tocadas, hasLength(1));
      expect(r.tocadas.single.paradas, 2);
      expect(r.tocadas.single.valor, closeTo(34.00, 0.001));
    });

    test('card da 99 não mistura com corrida aberta da Uber', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacoteUber,
            ['A caminho do passageiro', 'Comfort', '2,0 km', '6 min']),
        ev(t0.add(const Duration(minutes: 3)), pacote99, card99()),
        ev(t0.add(const Duration(minutes: 9)), pacoteUber,
            ['A caminho do destino', 'Finalizar corrida']),
      ]);
      expect(r.tocadas, hasLength(1));
      expect(r.tocadas.single.origem, 'Uber');
      expect(r.tocadas.single.valor, 0);
      expect(r.cardsPendentes.values.where((c) => c.app == '99').firstOrNull?.valor, closeTo(18.40, 0.001));
    });

    test('card pendente sobrevive serializado entre aberturas', () {
      final card = CardPendente.deLeitura(
          interpretarTela(pacote99, card99())!, t0);
      final volta = CardPendente.fromJson(card.toJson());
      expect(volta.valor, closeTo(18.40, 0.001));
      expect(volta.bairroDestino, 'Taquaral');
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        cardsPendentes: {'99': volta},
        eventos: [
          ev(t0.add(const Duration(minutes: 1)), pacote99,
              ['Corrida aceita'])
        ],
      );
      expect(r.tocadas.single.valor, closeTo(18.40, 0.001));
      expect(r.tocadas.single.valorDoCard, isTrue);
    });
  });

  group('reajuste a confirmar', () {
    test('termina uma já com outra aceita: anterior marcada', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
        // Próxima oferta chega e é aceita sem ver o fim da atual.
        ev(t0.add(const Duration(minutes: 19)), pacote99, [
          'Nova solicitação',
          '99Pop',
          'R\$ 12,00',
          '1,0 km',
          '4 min',
          '5,0 km',
          '14 min',
          'Taquaral, Campinas - SP',
          'Centro, Campinas - SP',
          'Aceitar',
          'Recusar',
        ]),
        ev(t0.add(const Duration(minutes: 19, seconds: 30)), pacote99,
            ['Corrida aceita']),
      ]);
      expect(r.tocadas, hasLength(2));
      final anterior =
          r.tocadas.firstWhere((c) => (c.valor - 18.40).abs() < 0.01);
      final nova =
          r.tocadas.firstWhere((c) => (c.valor - 12.00).abs() < 0.01);
      expect(anterior.status, 'fechada');
      expect(anterior.reajusteAConfirmar, isTrue);
      expect(nova.status, 'rascunho');
      expect(nova.reajusteAConfirmar, isFalse);
      expect(textoCorridaAnotada(anterior),
          contains('reajuste a confirmar'));
    });

    test('10 min estimados, 60 reais, sem valor final: marcada', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacoteUber, [
          'Viagem encontrada',
          'UberX',
          'R\$ 15,00',
          '1,0 km',
          '4 min',
          '4,0 km',
          '10 min',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
          'Aceitar',
          'Recusar',
        ]),
        ev(t0.add(const Duration(seconds: 15)), pacoteUber,
            ['A caminho do passageiro']),
        ev(t0.add(const Duration(minutes: 61)), pacoteUber,
            ['Como foi a viagem?', '60 min']),
      ]);
      final c = r.tocadas.single;
      expect(c.status, 'fechada');
      expect(c.valor, closeTo(15.00, 0.001));
      expect(c.tempoEstimadoMin, 10);
      expect(c.tempoMin, 60);
      expect(c.reajusteAConfirmar, isTrue);
    });

    test('tela final com valor confirma sozinho e desmarca', () {
      final r1 = processarEventosLeituraDetalhado(
          existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
        ev(t0.add(const Duration(minutes: 40)), pacote99,
            ['Corrida finalizada', '38 min']),
      ]);
      expect(r1.tocadas.single.reajusteAConfirmar, isTrue);
      final r2 = processarEventosLeituraDetalhado(
          existentes: r1.tocadas, eventos: [
        ev(t0.add(const Duration(minutes: 45)), pacote99,
            ['Última viagem', 'Você ganhou', 'R\$ 24,90']),
      ]);
      final c = r2.tocadas.single;
      expect(c.valor, closeTo(24.90, 0.001));
      expect(c.reajusteAConfirmar, isFalse);
    });

    test('duração normal sem valor final não marca', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
        ev(t0.add(const Duration(minutes: 20)), pacote99,
            ['Corrida finalizada', '19 min']),
      ]);
      expect(r.tocadas.single.status, 'fechada');
      expect(r.tocadas.single.reajusteAConfirmar, isFalse);
    });
  });

  group('pesquisa motoristas 24/12', () {
    test('Radar Selecionar é card, só confirma após atribuição', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacoteUber, [
          'Radar de Viagens',
          'Comfort',
          'R\$ 22,00',
          'R\$1,80/km',
          '3 min (1,2 km)',
          '15 min (9,5 km)',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
          'Selecionar',
        ]),
      ]);
      expect(r.tocadas, isEmpty);
      expect(r.cardsPendentes.values.where((c) => c.app == 'Uber').firstOrNull?.valor, closeTo(22.00, 0.001));
      final r2 = processarEventosLeituraDetalhado(
          existentes: const [],
          cardsPendentes: r.cardsPendentes,
          eventos: [
            ev(t0.add(const Duration(minutes: 1)), pacoteUber,
                ['A caminho do passageiro'])
          ]);
      expect(r2.tocadas.single.valor, closeTo(22.00, 0.001));
      expect(r2.tocadas.single.valorDoCard, isTrue);
    });

    test('lista 99 Escolher + card com metros e taxas', () {
      final l = interpretarTela(pacote99, [
        'Solicitações',
        'Escolha uma',
        'R\$53,60',
        'R\$1,16/km',
        'R\$1 de Taxa99 semanal',
        'R\$1,12 Tarifa base dinâmica incl.',
        '3 min (504 m)',
        '69 min (45,7 km)',
        'Escolher',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, closeTo(53.60, 0.001));
      expect(l.kmIda, closeTo(0.504, 0.001));
      expect(l.kmDestino, closeTo(45.7, 0.001));
      expect(l.tempoMin, 69);
    });

    test('fases 99 exatas confirmam o card', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, card99()),
        ev(t0.add(const Duration(seconds: 30)), pacote99,
            ['Embarcando passageiro', 'Chegue antes de 15:24']),
      ]);
      expect(r.tocadas.single.valor, closeTo(18.40, 0.001));
      expect(r.tocadas.single.status, 'rascunho');
    });

    test('Detalhes da corrida: você ganhou, nunca dinheiro recebido',
        () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, [
          'Nova solicitação',
          '99Pop',
          'R\$ 84,90',
          '2,0 km',
          '6 min',
          '30,0 km',
          '50 min',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
          'Aceitar',
          'Recusar',
        ]),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
        ev(t0.add(const Duration(minutes: 55)), pacote99, [
          'Detalhes da corrida',
          'Você ganhou R\$79,50',
          'Duração 1h18m',
          'Distância 35,4 km',
          'Tipo de corrida Pop',
          'Método de pagamento Dinheiro',
          'Dinheiro recebido R\$100,00',
          'Seus ganhos',
          'Pago pelo passageiro R\$92,00',
        ]),
      ]);
      final c = r.tocadas.single;
      expect(c.status, 'fechada');
      expect(c.valor, closeTo(79.50, 0.001));
      expect(c.tempoMin, 78);
      expect(c.kmDestino, closeTo(35.4, 0.001));
      expect(c.reajusteAConfirmar, isFalse);
      expect(r.divergencias.single, contains('divergiu do card'));
    });

    test('reajuste pra baixo: real muito menor também marca', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(t0, pacote99, [
          'Nova solicitação',
          '99Pop',
          'R\$ 40,00',
          '2,0 km',
          '6 min',
          '25,0 km',
          '60 min',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
          'Aceitar',
          'Recusar',
        ]),
        ev(t0.add(const Duration(seconds: 20)), pacote99,
            ['Corrida aceita']),
        ev(t0.add(const Duration(minutes: 26)), pacote99,
            ['Corrida finalizada', '25 min']),
      ]);
      expect(r.tocadas.single.reajusteAConfirmar, isTrue);
    });
  });

  group('contador de saúde', () {
    test('texto mostra valor capturado do card', () {
      final e = estadoLeitorDeMapa({'contValorCard': 7});
      expect(e.contValorCard, 7);
      expect(textoContadores(e, t0),
          contains('Valor capturado do card: 7 corrida(s)'));
    });
  });
}
