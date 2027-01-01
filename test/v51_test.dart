import 'package:controle/services/pedagios.dart';
import 'package:controle/widgets/mapa_rota.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Print do Marcus (25/12 11h57): rota direta sentido Cosmópolis
/// somava Paulínia B (retorno a Paulínia) + Paulínia A (direto) =
/// R$ 30,10. São dois trajetos: o direto passa abeam da B, a
/// dezenas de metros, sem atravessar.
const _rotaDiretaNorte = [
  PontoRota(-22.8200, -47.2000),
  PontoRota(-22.7500, -47.1600),
  PontoRota(-22.71305, -47.14338), // abeam de Paulínia B (~72 m)
  PontoRota(-22.7000, -47.1480),
  PontoRota(-22.69015, -47.15501), // Paulínia A, atravessada
  PontoRota(-22.6494, -47.1971), // Cosmópolis
];

/// Trajeto do retorno: entra na alça e atravessa a Paulínia B,
/// sem seguir pra A.
const _rotaRetorno = [
  PontoRota(-22.8200, -47.2000),
  PontoRota(-22.7500, -47.1600),
  PontoRota(-22.71305, -47.14268), // Paulínia B, atravessada
  PontoRota(-22.7050, -47.1650), // volta pra Paulínia
];

void main() {
  group('v51 Paulínia A e B são dois trajetos', () {
    test('direto sentido Cosmópolis: só Paulínia A, R\$ 12,60', () {
      final r = combinarDeteccao(_rotaDiretaNorte, const []);
      expect(r.pracas.map((p) => p.nome), ['Paulínia A']);
      expect(r.totalConhecido, closeTo(12.60, 0.001));
    });

    test('retorno a Paulínia: só Paulínia B, R\$ 17,50', () {
      final r = combinarDeteccao(_rotaRetorno, const []);
      expect(r.pracas.map((p) => p.nome), ['Paulínia B']);
      expect(r.totalConhecido, closeTo(17.50, 0.001));
    });

    test('geometria sobre os dois pontos: grupo exclusivo, fica a A',
        () {
      const rota = [
        PontoRota(-22.7500, -47.1600),
        PontoRota(-22.71305, -47.14268),
        PontoRota(-22.69015, -47.15501),
        PontoRota(-22.6494, -47.1971),
      ];
      final r = combinarDeteccao(rota, const []);
      expect(r.pracas.map((p) => p.nome), ['Paulínia A']);
      expect(r.totalConhecido, closeTo(12.60, 0.001));
    });

    test('volta direta sentido Campinas: A cobra também (v52)', () {
      // Correção v52: A é bidirecional (Alesp/iCarros 2009 e
      // experiência do Marcus, que paga na volta). B abeam, de
      // sentido único, continua fora do trajeto direto.
      final r =
          combinarDeteccao(_rotaDiretaNorte.reversed.toList(), const []);
      expect(r.pracas.map((p) => p.nome), ['Paulínia A']);
      expect(r.totalConhecido, closeTo(12.60, 0.001));
    });

    test('cabine OSM da B não ressuscita praça excluída pelo raio', () {
      // Direto passando a ~40 m da B: base exclui (raio 35 m) e a
      // cabine do OSM, dentro dos 45 m dela, também não entra.
      const rota = [
        PontoRota(-22.7500, -47.1600),
        PontoRota(-22.71305, -47.14307),
        PontoRota(-22.69015, -47.15501),
        PontoRota(-22.6494, -47.1971),
      ];
      final r = combinarDeteccao(rota, const [
        PontoPedagioOsm(-22.71305, -47.14268, 'Paulínia B - Sentido Externo',
            17.50,
            direcoes: [0]),
      ]);
      expect(r.pracas.map((p) => p.nome), ['Paulínia A']);
      expect(r.totalConhecido, closeTo(12.60, 0.001));
    });

    test('praças saem na ordem da viagem, com posição pro mapa', () {
      final r = combinarDeteccao(_rotaDiretaNorte, const []);
      expect(r.pracas.single.lat, closeTo(-22.69015, 0.0001));
      expect(r.pracas.single.lon, closeTo(-47.15501, 0.0001));
    });

    test('cache não mistura alternativas de mesma origem/destino',
        () async {
      Future<dynamic> vazio(Uri url) async => {'elements': []};
      // Mesmos extremos e mesmo nº de pontos, meios diferentes:
      // uma pelo direto (A), outra sem praça nenhuma.
      const alternativaA = [
        PontoRota(-22.8200, -47.2000),
        PontoRota(-22.7500, -47.1600),
        PontoRota(-22.71305, -47.14338),
        PontoRota(-22.69015, -47.15501),
        PontoRota(-22.6494, -47.1971),
      ];
      const alternativaSem = [
        PontoRota(-22.8200, -47.2000),
        PontoRota(-22.7800, -47.2300),
        PontoRota(-22.7200, -47.2200),
        PontoRota(-22.6800, -47.2100),
        PontoRota(-22.6494, -47.1971),
      ];
      final a = await detectarPedagios(alternativaA, buscador: vazio);
      final b = await detectarPedagios(alternativaSem, buscador: vazio);
      expect(a.totalConhecido, closeTo(12.60, 0.001));
      expect(b.temPedagio, isFalse);
    });
  });

  group('v51 mapa do trajeto', () {
    test('projeção Mercator: origem e cantos coerentes', () {
      final centro = projetarMercator(0, 0, 10);
      final escala = 256 * 1024.0;
      expect(centro.x, closeTo(escala / 2, 0.001));
      expect(centro.y, closeTo(escala / 2, 0.001));
      final norte = projetarMercator(-22.69, -47.155, 12);
      final sul = projetarMercator(-22.82, -47.20, 12);
      expect(norte.y, lessThan(sul.y));
      expect(norte.x, greaterThan(sul.x));
    });

    testWidgets('mapa mostra atribuição e recolhe no toque',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: MapaRota(
            geometria: _rotaDiretaNorte,
            pracas: [
              PracaDetectada(
                nome: 'Paulínia A',
                rodovia: 'SP-332',
                preco: 12.60,
                fonte: 'tabela',
                lat: -22.69015,
                lon: -47.15501,
              ),
            ],
          ),
        ),
      ));
      expect(find.text('Mapa do trajeto'), findsOneWidget);
      expect(find.text('© OpenStreetMap'), findsOneWidget);
      await tester.tap(find.text('Mapa do trajeto'));
      await tester.pump();
      expect(find.text('© OpenStreetMap'), findsNothing);
    });

    test('zoom cabe a rota na área sem estourar o teto de tiles', () {
      final zoom = zoomParaRota(_rotaDiretaNorte, const Size(360, 220));
      expect(zoom, inInclusiveRange(9, 13));
      final zoomCurta = zoomParaRota(
        const [PontoRota(-22.90, -47.06), PontoRota(-22.89, -47.05)],
        const Size(360, 220),
      );
      expect(zoomCurta, greaterThan(zoom));
    });
  });
}
