import 'package:controle/services/pedagios.dart';
import 'package:controle/services/rota.dart';
import 'package:flutter_test/flutter_test.dart';

/// Geometria simulada Hortolândia (Jd. Amanda) → Cumbica pela rota
/// mais rápida real (OSRM, 24/12): SP-101 → Bandeirantes →
/// Marginal Tietê → Dutra. Pontos sobre as praças atravessadas de
/// verdade (Itupeva, Caieiras) e abeam das fantasmas do print:
/// Campo Limpo (sentido interior, ~53 m), P2/P3 do Rodoanel no
/// entroncamento (~31 m/~65 m).
const _rotaCumbica = [
  PontoRota(-22.8862, -47.2361), // Rua Duarte da Costa, Hortolândia
  PontoRota(-22.9500, -47.1500),
  PontoRota(-23.0582, -47.0443), // Itupeva (sentido capital)
  PontoRota(-23.1500, -46.9500),
  PontoRota(-23.2500, -46.8700),
  PontoRota(-23.3229, -46.8227), // abeam de Campo Limpo (interior)
  PontoRota(-23.3472, -46.8133), // Caieiras (sentido capital)
  PontoRota(-23.4270, -46.7596), // abeam do P3 do Rodoanel
  PontoRota(-23.4395, -46.7579), // abeam do P2 do Rodoanel
  PontoRota(-23.5100, -46.7200), // Marginal Tietê
  PontoRota(-23.5261, -46.5883), // pórtico Marginal Tietê
  PontoRota(-23.5227, -46.5859), // pórtico Tatuapé
  PontoRota(-23.5096, -46.5735), // pórtico Vila Maria
  PontoRota(-23.4957, -46.5560), // pórtico Aricanduva
  PontoRota(-23.4844, -46.5392), // pórtico Tiradentes
  PontoRota(-23.4636, -46.4955), // pórtico Aeroporto
  PontoRota(-23.4379, -46.4806), // Cumbica
];

/// Pontos do OSM como vieram do Overpass real (24/12), com sentido
/// e tarifa: fantasmas P2/P3/Campo Limpo, cabines cobertas pela
/// base e pórticos free flow da Dutra expressa (tarifa por trecho,
/// charge condicional = sem preço simples).
const _osmCumbica = [
  PontoPedagioOsm(-23.32289, -46.82324, 'Pedágio Campo Limpo (sentido interior)',
      14.50,
      direcoes: [178]),
  PontoPedagioOsm(-23.34722, -46.81326, 'Pedágio Caieiras (sentido Capital/Sul)',
      14.50,
      direcoes: [316]),
  PontoPedagioOsm(-23.05800, -47.04400, 'Pedágio Itupeva (sentido Sul)', 14.30,
      direcoes: [140]),
  PontoPedagioOsm(-23.42699, -46.76024, 'P3 - Bandeirantes (externa)', 3.65,
      direcoes: [172]),
  PontoPedagioOsm(-23.43946, -46.75826, 'P2 - Bandeirantes (interna)', 3.65,
      direcoes: [330]),
  PontoPedagioOsm(-23.52607, -46.58835, 'Marginal Tietê', null,
      direcoes: [37], ehPortico: true),
  PontoPedagioOsm(-23.52267, -46.58590, 'Tatuapé', null,
      direcoes: [38], ehPortico: true),
  PontoPedagioOsm(-23.50964, -46.57353, 'Vila Maria', null,
      direcoes: [45], ehPortico: true),
  PontoPedagioOsm(-23.49572, -46.55599, 'Aricanduva', null,
      direcoes: [54], ehPortico: true),
  PontoPedagioOsm(-23.48440, -46.53921, 'Tiradentes Sentido SP', null,
      direcoes: [55], ehPortico: true),
  PontoPedagioOsm(-23.46364, -46.49554, 'Aeroporto', null,
      direcoes: [68, 248], ehPortico: true),
  // Pórtico do sentido oposto, sobre a geometria: não atravessa.
  PontoPedagioOsm(-23.50930, -46.57264, 'Pedágio free flow', null,
      direcoes: [220], ehPortico: true),
];

void main() {
  group('v38 pedágio só da rota escolhida', () {
    test('Hortolândia → Cumbica: R\$ 28,80, sem praça fantasma', () {
      final resultado = combinarDeteccao(_rotaCumbica, _osmCumbica);
      final nomes = resultado.pracas.map((p) => p.nome).toList();
      // Itupeva + Caieiras = os "quase 30 reais" do Marcus.
      expect(resultado.totalConhecido, closeTo(28.80, 0.001));
      expect(nomes, containsAll(['Itupeva', 'Caieiras']));
      // Fantasmas do print fora: par direcional oposto e Rodoanel.
      expect(nomes, isNot(contains('Campo Limpo')));
      expect(nomes.join(' '), isNot(contains('P2')));
      expect(nomes.join(' '), isNot(contains('P3')));
      // Free flow da Dutra: um alerta consolidado, não a lista de
      // pórticos (Marginal Tietê, Tatuapé, Vila Maria...).
      final semPreco =
          resultado.pracas.where((p) => p.preco == null).toList();
      expect(semPreco, hasLength(1));
      expect(semPreco.single.nome, contains('free flow'));
      expect(resultado.pracas, hasLength(3));
    });

    test('volta Cumbica → Hortolândia: par direcional cobra Campo Limpo',
        () {
      final volta = _rotaCumbica.reversed.toList();
      final daBase = pracasDaBaseNaRota(volta);
      final nomes = daBase.map((p) => p.nome).toList();
      expect(nomes, contains('Campo Limpo'));
      expect(nomes, isNot(contains('Caieiras')));
      expect(nomes, contains('Itupeva'));
    });

    test('cabine de rodovia paralela e de sentido oposto não entra', () {
      // Reta sentido sul; cabines a 65 m (paralela, mesmo sentido),
      // a 30 m (sentido oposto) e sobre a pista (atravessada).
      const rota = [
        PontoRota(-23.3000, -46.8200),
        PontoRota(-23.3500, -46.8200),
        PontoRota(-23.4000, -46.8200),
      ];
      final resultado = combinarDeteccao(rota, const [
        PontoPedagioOsm(-23.3500, -46.82065, 'Paralela', 3.65,
            direcoes: [180]),
        PontoPedagioOsm(-23.3600, -46.82030, 'Sentido oposto', 3.65,
            direcoes: [0]),
        PontoPedagioOsm(-23.3700, -46.82000, 'Atravessada', 10.00,
            direcoes: [180]),
      ], base: const []);
      expect(resultado.pracas.map((p) => p.nome), ['Atravessada']);
      expect(resultado.totalConhecido, closeTo(10.00, 0.001));
      expect(resultado.temSemPreco, isFalse);
    });

    test('pórtico free flow fora da rota não alerta', () {
      const rota = [
        PontoRota(-23.3000, -46.8200),
        PontoRota(-23.4000, -46.8200),
      ];
      final resultado = combinarDeteccao(rota, const [
        // 200 m ao lado: via que a rota não usa.
        PontoPedagioOsm(-23.3500, -46.82200, 'Pórtico vizinho', null,
            direcoes: [180], ehPortico: true),
      ], base: const []);
      expect(resultado.temPedagio, isFalse);
      expect(resultado.temSemPreco, isFalse);
    });

    test('pórticos com tarifa simples somam num item só', () {
      const rota = [
        PontoRota(-23.3000, -46.8200),
        PontoRota(-23.4000, -46.8200),
      ];
      final resultado = combinarDeteccao(rota, const [
        PontoPedagioOsm(-23.3300, -46.82000, 'Pórtico 1', 4.80,
            direcoes: [180], ehPortico: true),
        PontoPedagioOsm(-23.3700, -46.82000, 'Pórtico 2', 4.80,
            direcoes: [180], ehPortico: true),
      ], base: const []);
      expect(resultado.pracas, hasLength(1));
      expect(resultado.totalConhecido, closeTo(9.60, 0.001));
      expect(resultado.temSemPreco, isFalse);
    });

    test('rumo em janela: alça curta não inverte o sentido da viagem',
        () {
      // Viagem sentido sul com um jog curto pro norte perto da
      // praça direcional; o rumo da janela continua sul.
      const rota = [
        PontoRota(-23.2900, -46.8200),
        PontoRota(-23.3200, -46.8200),
        PontoRota(-23.3203, -46.8197),
        PontoRota(-23.3198, -46.8194),
        PontoRota(-23.3500, -46.8200),
      ];
      const base = [
        PracaConhecida('Sentido Sul', 'SP-000', -23.3198, -46.8194, 10,
            rumoCobradoGraus: 180),
      ];
      expect(pracasDaBaseNaRota(rota, base: base), hasLength(1));
      expect(
          pracasDaBaseNaRota(rota.reversed.toList(), base: base), isEmpty);
    });

    test('parse Overpass traz sentido e pórtico', () {
      final pontos = parseOverpassPedagios({
        'elements': [
          {
            'type': 'node',
            'lat': -23.43946,
            'lon': -46.75826,
            'tags': {
              'barrier': 'toll_booth',
              'note': 'P2 - Bandeirantes (interna)',
              'direction': '330',
              'charge': '3.65BRL/motorcar',
            },
          },
          {
            'type': 'node',
            'lat': -23.46364,
            'lon': -46.49554,
            'tags': {
              'highway': 'toll_gantry',
              'note': 'Aeroporto',
              'direction': '68;248',
              'charge': 'Mo-Fr 5.44BRL/motorcar;Sa-Su 1.81BRL/motorcar',
            },
          },
        ],
      });
      expect(pontos[0].direcoes, [330]);
      expect(pontos[0].ehPortico, isFalse);
      expect(pontos[1].direcoes, [68, 248]);
      expect(pontos[1].ehPortico, isTrue);
      // Tarifa condicional por dia não vira preço simples.
      expect(pontos[1].preco, isNull);
    });
  });

  group('v38 alternativas de rota', () {
    test('mais rápida primeiro, não a mais curta; sem duplicada', () {
      final rotas = parseRotasOsrm({
        'code': 'Ok',
        'routes': [
          // Mais curta, porém mais lenta.
          {'distance': 110500.0, 'duration': 5640.0},
          // Mais rápida.
          {'distance': 112000.0, 'duration': 4980.0},
          // Duplicada da mais rápida.
          {'distance': 112300.0, 'duration': 5040.0},
        ],
      });
      expect(rotas, hasLength(2));
      expect(rotas.first.km, 112.0);
      expect(rotas.first.tempoMin, 83);
      expect(rotas.last.km, 110.5);
      expect(rotas.last.tempoMin, 94);
    });

    test('resposta inválida: lista vazia', () {
      expect(parseRotasOsrm({'code': 'NoRoute', 'routes': []}), isEmpty);
      expect(parseRotasOsrm(null), isEmpty);
    });
  });
}
