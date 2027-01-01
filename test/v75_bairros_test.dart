import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

// v75 (Marcus 28/12): bairro de embarque/destino não preenchia
// quando o card trazia endereço sem UF. Endereço completo é
// usado no processo e descartado; o nativo emite só o trecho
// "Local: Bairro, Cidade" e o parser aceita esse trecho.
void main() {
  group('v75 bairros do endereço sem UF', () {
    test('trecho Local preenche embarque e destino, sem UF', () {
      final l = interpretarTela('com.app99.driver', [
        'A caminho do passageiro',
        'Valor R\$ 10,76',
        '1,2 km até o passageiro',
        'Viagem de 3,4 km • 9 min',
        'Local: Jardim Amanda, Hortolândia',
        'Local: Centro, Campinas',
        'Iniciar corrida',
      ]);
      expect(l, isNotNull);
      expect(l!.bairroEmbarque, 'Jardim Amanda');
      expect(l.cidadeEmbarque, 'Hortolândia');
      expect(l.ufEmbarque, '');
      expect(l.bairroDestino, 'Centro');
      expect(l.cidadeDestino, 'Campinas');
    });

    test('texto livre Bairro, Cidade sem prefixo continua fora', () {
      final l = interpretarTela('com.app99.driver', [
        'A caminho do passageiro',
        'Valor R\$ 10,76',
        'Rocha Eterna, Meu Jesus',
        'Iniciar corrida',
      ]);
      expect(l, isNotNull);
      expect(l!.bairroEmbarque, '');
      expect(l.bairroDestino, '');
    });

    test('trecho só com bairro preenche bairro', () {
      final l = interpretarTela('com.app99.driver', [
        'A caminho do destino',
        'Valor R\$ 12,00',
        'Local: Taquaral',
        'Encerrar corrida',
      ]);
      expect(l, isNotNull);
      expect(l!.bairroDestino, 'Taquaral');
    });

    test('UF completa pelo Photon só com casamento forte', () async {
      const c = Corrida(
        data: '2026-12-28',
        hora: '07:03',
        valor: 10.76,
        origem: '99',
        bairroEmbarque: 'Jardim Amanda',
        cidadeEmbarque: 'Hortolândia',
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
      );
      final consultas = <String>[];
      final completa = await completarUfLocais(
        c,
        buscar: (q) async {
          consultas.add(q);
          return [
            (
              distrito: q.startsWith('Jardim') ? 'Jardim Amanda' : 'Centro',
              cidadeUf: q.contains('Hortolândia')
                  ? 'Hortolândia - SP'
                  : 'Campinas - SP',
            ),
          ];
        },
      );
      expect(completa.ufEmbarque, 'SP');
      expect(completa.ufDestino, 'SP');
      // Consulta é só bairro+cidade, nunca endereço completo.
      expect(consultas, ['Jardim Amanda, Hortolândia', 'Centro, Campinas']);
    });

    test('sem casamento ou sem rede, UF fica vazia e não quebra',
        () async {
      const c = Corrida(
        data: '2026-12-28',
        hora: '07:03',
        valor: 10.76,
        origem: '99',
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
      );
      final outraCidade = await completarUfLocais(
        c,
        buscar: (_) async => [(distrito: 'Centro', cidadeUf: 'Santos - SP')],
      );
      expect(outraCidade.ufDestino, '');
      final semRede = await completarUfLocais(
        c,
        buscar: (_) async => throw Exception('sem rede'),
      );
      expect(semRede.ufDestino, '');
    });
  });
}
