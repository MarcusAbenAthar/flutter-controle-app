import 'package:controle/services/rota.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _feature(Map<String, dynamic> props,
        {double lat = -22.91, double lon = -47.06}) =>
    {
      'properties': {'countrycode': 'BR', 'state': 'São Paulo', ...props},
      'geometry': {
        'coordinates': [lon, lat]
      },
    };

void main() {
  group('v34 busca gratuita Photon (empresa e endereço)', () {
    test('empresa pelo nome: título é o nome, subtítulo é o endereço', () {
      final sugestoes = parseSugestoesPhoton({
        'features': [
          _feature({
            'name': 'Henkel',
            'street': 'Avenida José Alves de Oliveira',
            'housenumber': '5200',
            'district': 'Distrito Industrial',
            'city': 'Jundiaí',
            'postcode': '13213-105',
            'osm_key': 'industrial',
            'osm_value': 'factory',
          }, lat: -23.18, lon: -46.88),
        ],
      }, 'Henkel');
      expect(sugestoes, hasLength(1));
      final s = sugestoes.single;
      expect(s.ehEmpresa, isTrue);
      expect(s.titulo, 'Henkel');
      expect(s.subtitulo, contains('Avenida José Alves de Oliveira, 5200'));
      expect(s.subtitulo, contains('Jundiaí - SP'));
      expect(s.textoSelecionado('Henkel'),
          'Henkel — Avenida José Alves de Oliveira, 5200, Distrito Industrial, Jundiaí - SP');
      expect(s.lat, isNotNull);
    });

    test('endereço com número continua rua, sem virar empresa', () {
      final sugestoes = parseSugestoesPhoton({
        'features': [
          _feature({
            'name': 'Rua Duarte da Costa',
            'street': 'Rua Duarte da Costa',
            'housenumber': '191',
            'district': 'Jardim Amanda',
            'city': 'Hortolândia',
            'osm_key': 'highway',
            'osm_value': 'residential',
          }, lat: -22.86, lon: -47.22),
        ],
      }, 'Rua Duarte da Costa 191');
      final s = sugestoes.single;
      expect(s.ehEmpresa, isFalse);
      expect(s.titulo, 'Rua Duarte da Costa, 191');
      expect(s.textoSelecionado('Rua Duarte da Costa 191'),
          contains('Hortolândia - SP'));
    });

    test('local perto do motorista vem antes do homônimo longe (v81: sem viés fixo)', () {
      final sugestoes = parseSugestoesPhoton({
        'features': [
          _feature({
            'name': 'Hospital Municipal',
            'street': 'Rua Longe',
            'city': 'São Paulo',
            'osm_key': 'amenity',
            'osm_value': 'hospital',
          }, lat: -23.55, lon: -46.63),
          _feature({
            'name': 'Hospital Municipal',
            'street': 'Rua Perto',
            'city': 'Campinas',
            'osm_key': 'amenity',
            'osm_value': 'hospital',
          }),
        ],
      }, 'Hospital Municipal',
          referenciaLat: -22.91, referenciaLon: -47.06, referenciaReal: true);
      expect(sugestoes.first.subtitulo, contains('Campinas'));
    });

    test('sem resultado e fora do Brasil: lista vazia', () {
      expect(parseSugestoesPhoton({'features': []}, 'xyz'), isEmpty);
      expect(
          parseSugestoesPhoton({
            'features': [
              _feature({'name': 'Loja', 'countrycode': 'US'})
            ]
          }, 'Loja'),
          isEmpty);
      expect(parseSugestoesPhoton(null, 'xyz'), isEmpty);
    });

    test('cache: mesma busca não chama a rede de novo', () async {
      var chamadas = 0;
      Future<dynamic> falso(Uri url) async {
        chamadas++;
        expect(url.host, 'photon.komoot.io');
        return {
          'features': [
            _feature({
              'name': 'Shopping Teste',
              'street': 'Avenida Central',
              'city': 'Campinas',
              'osm_key': 'shop',
              'osm_value': 'mall',
            })
          ]
        };
      }

      final a = await buscarSugestoes('Shopping Teste v34', buscador: falso);
      final b = await buscarSugestoes('shopping teste v34', buscador: falso);
      expect(a.single.titulo, 'Shopping Teste');
      expect(b.single.titulo, 'Shopping Teste');
      expect(chamadas, 1);
    });

    test('sem rede: erro claro, km manual continua possível', () async {
      Future<dynamic> semRede(Uri url) async =>
          throw Exception('Sem conexão para buscar. Confira a internet ou '
              'preencha KM e tempo manualmente.');
      await expectLater(
        buscarSugestoes('empresa sem rede v34', buscador: semRede),
        throwsA(predicate(
            (e) => e.toString().contains('preencha KM e tempo manualmente'))),
      );
    });
  });

  group('v34 rota OSRM', () {
    test('parse km/tempo e resposta inválida', () {
      final rota = parseRotaOsrm({
        'code': 'Ok',
        'routes': [
          {'distance': 48123.0, 'duration': 3060.0}
        ],
      });
      expect(rota!.km, 48.1);
      expect(rota.tempoMin, 51);
      expect(parseRotaOsrm({'code': 'NoRoute', 'routes': []}), isNull);
      expect(parseRotaOsrm(null), isNull);
    });

    test('rota com coordenadas selecionadas não geocodifica', () async {
      final urls = <String>[];
      Future<dynamic> falso(Uri url) async {
        urls.add(url.host);
        return {
          'code': 'Ok',
          'routes': [
            {'distance': 30000.0, 'duration': 3600.0}
          ],
        };
      }

      final rotas = await buscarRotas(
        inicio: 'Casa',
        destino: 'Henkel — Jundiaí',
        inicioSel: const SugestaoEndereco(
            titulo: 'Casa', subtitulo: '', lat: -22.86, lon: -47.22),
        destinoSel: const SugestaoEndereco(
            titulo: 'Henkel',
            subtitulo: '',
            lat: -23.18,
            lon: -46.88,
            ehEmpresa: true),
        buscador: falso,
      );
      expect(rotas.single.km, 30.0);
      expect(urls, ['router.project-osrm.org']);
    });
  });
}
