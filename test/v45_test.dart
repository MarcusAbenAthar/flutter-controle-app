import 'package:controle/services/rota.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _feature(Map<String, dynamic> props,
        {double lat = -22.86, double lon = -47.22}) =>
    {
      'properties': {'countrycode': 'BR', 'state': 'São Paulo', ...props},
      'geometry': {
        'coordinates': [lon, lat]
      },
    };

void main() {
  group('v45 busca Orçamento: dedupe, proximidade, variações', () {
    test('trechos da mesma rua não duplicam (caso Lírios do Campo)', () {
      final sugestoes = parseSugestoesPhoton({
        'features': [
          _feature({
            'name': 'Rua Lirios do Campo',
            'district': 'Adventista Campineiro',
            'city': 'Hortolândia',
            'osm_key': 'highway',
          }, lat: -22.8917, lon: -47.2178),
          _feature({
            'name': 'Rua Lirios do Campo',
            'district': 'Adventista Campineiro',
            'city': 'Hortolândia',
            'osm_key': 'highway',
          }, lat: -22.8922, lon: -47.2163),
          _feature({
            'name': 'Rua Lirios do Campo',
            'district': 'Adventista Campineiro',
            'city': 'Hortolândia',
            'osm_key': 'highway',
          }, lat: -22.8907, lon: -47.2214),
          _feature({
            'name': 'Rua das Azaleias',
            'district': 'Jardim Santana',
            'city': 'Hortolândia',
            'osm_key': 'highway',
          }, lat: -22.8744, lon: -47.2042),
        ],
      }, 'azaléias do campo Hortolândia');
      expect(
          sugestoes.where((s) => s.titulo.contains('Lirios')), hasLength(1));
    });

    test('mesma rua em cidades diferentes não é duplicado', () {
      final sugestoes = deduplicarSugestoes(const [
        SugestaoEndereco(
            titulo: 'Rua das Flores',
            subtitulo: 'Centro • Hortolândia - SP',
            cidadeUf: 'Hortolândia - SP',
            lat: -22.86,
            lon: -47.22),
        SugestaoEndereco(
            titulo: 'Rua das Flores',
            subtitulo: 'Centro • Sumaré - SP',
            cidadeUf: 'Sumaré - SP',
            lat: -22.82,
            lon: -47.27),
      ]);
      expect(sugestoes, hasLength(2));
    });

    test('perto da partida vem antes, com distância preenchida', () {
      final ordenadas = ordenarSugestoes(
        const [
          SugestaoEndereco(
              titulo: 'Condomínio Portal Longe',
              subtitulo: 'Campinas - SP',
              cidadeUf: 'Campinas - SP',
              lat: -22.95,
              lon: -47.00,
              ehEmpresa: true),
          SugestaoEndereco(
              titulo: 'Condomínio Portal Perto',
              subtitulo: 'Hortolândia - SP',
              cidadeUf: 'Hortolândia - SP',
              lat: -22.865,
              lon: -47.215,
              ehEmpresa: true),
        ],
        'condomínio portal',
        referenciaLat: -22.86,
        referenciaLon: -47.22,
        referenciaReal: true,
      );
      expect(ordenadas.first.titulo, contains('Perto'));
      expect(ordenadas.first.distanciaKm, isNotNull);
      expect(ordenadas.first.distanciaKm!, lessThan(1));
    });

    test('cidade digitada desempata a favor dela', () {
      final ordenadas = ordenarSugestoes(
        const [
          SugestaoEndereco(
              titulo: 'Rua das Azaleias',
              subtitulo: 'Assunção • São Bernardo do Campo - SP',
              cidadeUf: 'São Bernardo do Campo - SP',
              lat: -23.72,
              lon: -46.56),
          SugestaoEndereco(
              titulo: 'Rua das Azaleias',
              subtitulo: 'Jardim Santana • Hortolândia - SP',
              cidadeUf: 'Hortolândia - SP',
              lat: -22.874,
              lon: -47.204),
        ],
        'azaleias Hortolândia',
      );
      expect(ordenadas.first.cidadeUf, contains('Hortolândia'));
    });

    test('variações: sem condomínio, com portal, sem acento', () {
      final v = variacoesConsultaBusca('condomínio azaléias do campo');
      expect(v, contains('azaléias campo'));
      expect(v.any((e) => e.startsWith('portal ')), isTrue);
      expect(variacoesConsultaBusca('portal lírios'), isNot(contains('portal portal lírios')));
    });

    test('correspondência forte só quando o nome casa de verdade', () {
      const ruas = [
        SugestaoEndereco(titulo: 'Rua das Azaleias', subtitulo: ''),
        SugestaoEndereco(titulo: 'Rua Lirios do Campo', subtitulo: ''),
      ];
      expect(
          buscaTemCorrespondenciaForte(ruas, 'azaléias do campo Hortolândia'),
          isFalse);
      const condo = [
        SugestaoEndereco(
            titulo: 'Portal Azaléias do Campo',
            subtitulo: 'Jardim das Colinas • Hortolândia - SP',
            cidadeUf: 'Hortolândia - SP',
            ehEmpresa: true),
      ];
      expect(
          buscaTemCorrespondenciaForte(condo, 'azaléias do campo Hortolândia'),
          isTrue);
    });

    test('condomínio landuse vira local com nome no título', () {
      final sugestoes = parseSugestoesPhoton({
        'features': [
          _feature({
            'name': 'Portal Quinta Dos Eucaliptos',
            'district': 'Adventista Campineiro',
            'city': 'Hortolândia',
            'osm_key': 'landuse',
            'osm_value': 'residential',
          }, lat: -22.8965, lon: -47.2186),
        ],
      }, 'quinta dos eucaliptos');
      expect(sugestoes.single.ehEmpresa, isTrue);
      expect(sugestoes.single.titulo, 'Portal Quinta Dos Eucaliptos');
    });

    test('sem casa forte, tenta variação e acha o Portal', () async {
      final consultas = <String>[];
      Future<dynamic> falso(Uri url) async {
        final q = url.queryParameters['q'] ?? '';
        consultas.add(q);
        if (q.startsWith('portal')) {
          return {
            'features': [
              _feature({
                'name': 'Portal Azaléias do Campo',
                'street': 'Avenida Thereza Ana Cecon Breda',
                'housenumber': '1721',
                'district': 'Jardim das Colinas',
                'city': 'Hortolândia',
                'osm_key': 'landuse',
                'osm_value': 'residential',
              }, lat: -22.8542, lon: -47.2279),
            ]
          };
        }
        return {
          'features': [
            _feature({
              'name': 'Rua das Azaleias',
              'district': 'Jardim Santana',
              'city': 'Hortolândia',
              'osm_key': 'highway',
            }, lat: -22.8744, lon: -47.2042),
          ]
        };
      }

      final sugestoes = await buscarSugestoes('azaléias do campo v45',
          buscador: falso);
      expect(consultas.length, greaterThan(1));
      expect(sugestoes.first.titulo, 'Portal Azaléias do Campo');
      // Cache: repetir não chama a rede.
      final antes = consultas.length;
      await buscarSugestoes('azaléias do campo v45', buscador: falso);
      expect(consultas.length, antes);
      // Parcial por prefixo sai do cache sem rede.
      final parcial = sugestoesEmCache('azaléias do campo v45 hortolândia');
      expect(parcial, isNotNull);
    });
  });
}
