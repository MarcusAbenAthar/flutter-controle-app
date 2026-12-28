import 'package:controle/services/pedagios.dart';
import 'package:controle/services/rota.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rota sintética norte pela SP-332 passando por Paulínia B e A
/// (o trajeto do print: Jd. Amanda/Hortolândia → Santa Casa de
/// Cosmópolis, ~40 km).
const _rotaPaulina = [
  PontoRota(-22.9002, -47.2358),
  PontoRota(-22.8200, -47.2000),
  PontoRota(-22.7500, -47.1600),
  PontoRota(-22.7130, -47.1427), // Paulínia B
  PontoRota(-22.7000, -47.1480),
  PontoRota(-22.6902, -47.1550), // Paulínia A
  PontoRota(-22.6494, -47.1971),
];

/// Rota urbana curta sem rodovia pedagiada.
const _rotaUrbana = [
  PontoRota(-22.9099, -47.0626),
  PontoRota(-22.9000, -47.0500),
  PontoRota(-22.8900, -47.0400),
];

void main() {
  group('v37 pedágios da rota', () {
    test('rota com praças conhecidas soma só a ida (print Paulínia)', () {
      // v51: Paulínia A (direto) e B (retorno) são dois trajetos;
      // nunca somam. Direto sentido Cosmópolis = só a A.
      final resultado = combinarDeteccao(_rotaPaulina, const []);
      expect(resultado.temPedagio, isTrue);
      expect(resultado.pracas.map((p) => p.nome), ['Paulínia A']);
      expect(resultado.totalConhecido, closeTo(12.60, 0.001));
      expect(resultado.temSemPreco, isFalse);
      expect(resultado.pracas.every((p) => p.fonte == 'tabela'), isTrue);
    });

    test('volta Cosmópolis → Hortolândia: A cobra nos dois sentidos (v52)',
        () {
      // Correção v52 (Alesp/iCarros 2009 + Marcus paga na volta):
      // Paulínia A é bidirecional; B é sentido único da alça e
      // não entra na volta direta, mesmo com a geometria sintética
      // passando sobre o ponto dela.
      final resultado =
          combinarDeteccao(_rotaPaulina.reversed.toList(), const []);
      expect(resultado.pracas.map((p) => p.nome), ['Paulínia A']);
      expect(resultado.totalConhecido, closeTo(12.60, 0.001));
    });

    test('rota sem pedágio: nada detectado, sem fingir preço', () {
      final resultado = combinarDeteccao(_rotaUrbana, const []);
      expect(resultado.temPedagio, isFalse);
      expect(resultado.totalConhecido, 0);
      expect(resultado.verificacaoCompleta, isTrue);
    });

    test('praça do OSM fora da base, sem tarifa: alerta sem preço', () {
      final resultado = combinarDeteccao(_rotaUrbana, const [
        PontoPedagioOsm(-22.9000, -47.0500, 'Praça Nova - 1', null),
        PontoPedagioOsm(-22.9001, -47.0501, 'Praça Nova - 2', null),
      ]);
      // Duas cabines da mesma praça contam uma vez.
      expect(resultado.pracas, hasLength(1));
      expect(resultado.temSemPreco, isTrue);
      expect(resultado.pracas.single.preco, isNull);
      expect(resultado.pracas.single.fonte, 'desconhecida');
      expect(resultado.totalConhecido, 0);
    });

    test('praça do OSM com tarifa charge entra rotulada como osm', () {
      final resultado = combinarDeteccao(_rotaUrbana, const [
        PontoPedagioOsm(-22.9000, -47.0500, 'Praça Nova', 9.90),
      ]);
      expect(resultado.pracas.single.preco, 9.90);
      expect(resultado.pracas.single.fonte, 'osm');
      expect(resultado.totalConhecido, 9.90);
    });

    test('cabine do OSM de praça da base não duplica a soma', () {
      final resultado = combinarDeteccao(_rotaPaulina, const [
        PontoPedagioOsm(-22.71305, -47.14268, 'Paulínia B - Sentido Externo',
            17.50),
        PontoPedagioOsm(-22.69019, -47.15510, 'Paulínia A 1', 12.60),
        PontoPedagioOsm(-22.69010, -47.15493, 'Paulínia A 2', 12.60),
      ]);
      expect(resultado.pracas, hasLength(1));
      expect(resultado.totalConhecido, closeTo(12.60, 0.001));
    });

    test('parse Overpass: desativada e tarifa zero ficam fora', () {
      final pontos = parseOverpassPedagios({
        'elements': [
          {
            'type': 'node',
            'lat': -22.71305,
            'lon': -47.14268,
            'tags': {
              'barrier': 'toll_booth',
              'note': 'Paulínia B - Sentido Externo',
              'charge':
                  '17.50BRL/motorcar;8.75BRL/motorcycle;17.50BRL/hgv/axle',
            },
          },
          {
            'type': 'node',
            'lat': -22.86014,
            'lon': -47.28847,
            'tags': {
              'barrier': 'toll_booth',
              'note': 'Sumaré',
              'description': 'Pedágio desativado. Tarifas zeradas.',
              'charge': '12.80BRL/motorcar',
            },
          },
          {
            'type': 'way',
            'center': {'lat': -22.9, 'lon': -47.05},
            'tags': {'highway': 'toll_gantry', 'name': 'Pórtico Teste'},
          },
        ],
      });
      expect(pontos, hasLength(2));
      expect(pontos.first.preco, 17.50);
      expect(pontos.last.nome, 'Pórtico Teste');
      expect(pontos.last.preco, isNull);
      expect(parseChargeOsm('0.00BRL/motorcar'), 0);
      expect(parseChargeOsm(null), isNull);
      expect(parseChargeOsm('sem tarifa'), isNull);
    });

    test('praça de sentido único só cobra no rumo certo', () {
      const base = [
        PracaConhecida('Sentido Norte', 'SP-000', -22.9000, -47.0500, 10,
            rumoCobradoGraus: 0),
      ];
      final norte = pracasDaBaseNaRota(_rotaUrbana, base: base);
      expect(norte, hasLength(1));
      final sul = pracasDaBaseNaRota(_rotaUrbana.reversed.toList(),
          base: base);
      expect(sul, isEmpty);
    });

    test('sem rede no Overpass: base local vale, conferência incompleta',
        () async {
      Future<dynamic> semRede(Uri url) async =>
          throw Exception('sem conexão');
      final resultado =
          await detectarPedagios(_rotaPaulina, buscador: semRede);
      expect(resultado.verificacaoCompleta, isFalse);
      expect(resultado.totalConhecido, closeTo(12.60, 0.001));
    });

    test('detecção completa com Overpass simulado e cache por rota',
        () async {
      var chamadas = 0;
      Future<dynamic> falso(Uri url) async {
        chamadas++;
        expect(url.host, 'overpass-api.de');
        return {
          'elements': [
            {
              'type': 'node',
              'lat': -22.71305,
              'lon': -47.14268,
              'tags': {
                'barrier': 'toll_booth',
                'note': 'Paulínia B - Sentido Externo',
                'charge': '17.50BRL/motorcar',
              },
            },
          ],
        };
      }

      // Geometria levemente diferente para não bater no cache do
      // teste anterior.
      const rota = [
        PontoRota(-22.9003, -47.2359),
        PontoRota(-22.7130, -47.1427),
        PontoRota(-22.6902, -47.1550),
        PontoRota(-22.6495, -47.1972),
      ];
      final a = await detectarPedagios(rota, buscador: falso);
      final b = await detectarPedagios(rota, buscador: falso);
      expect(a.verificacaoCompleta, isTrue);
      expect(a.totalConhecido, closeTo(12.60, 0.001));
      expect(b.totalConhecido, closeTo(12.60, 0.001));
      expect(chamadas, 1);
    });

    test('geometria do OSRM é parseada para a detecção', () {
      final rota = parseRotaOsrm({
        'code': 'Ok',
        'routes': [
          {
            'distance': 39700.0,
            'duration': 2400.0,
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                [-47.2358, -22.9002],
                [-47.1427, -22.7130],
                [-47.1971, -22.6494],
              ],
            },
          }
        ],
      });
      expect(rota!.km, 39.7);
      expect(rota.geometria, hasLength(3));
      expect(rota.geometria.first.lat, closeTo(-22.9002, 0.0001));
      expect(rota.geometria.first.lon, closeTo(-47.2358, 0.0001));
    });
  });
}
