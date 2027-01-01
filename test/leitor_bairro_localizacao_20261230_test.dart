import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_corridas.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/localizacao.dart';
import 'package:flutter_test/flutter_test.dart';

// 30/12: corrida 99 das 07:42 (R$ 24,90, 15,6 km, 25 min,
// 4,2 km de ida, 1 parada) estava rascunho rotulada
// "aguardando valor" COM valor, e os bairros vazios. Causas:
// rótulo da aba Corridas ignorava o valor do card e o extrator
// de bairro não cobria formatos reais do endereço da 99.
// Localização precisa entra como opt-in (bairro do embarque/
// paradas/desembarque, só bairro/cidade/UF).
void main() {
  group('rótulo do rascunho com valor do card', () {
    Corrida corrida({required double valor, String status = 'rascunho'}) =>
        Corrida(
          data: '2026-12-30',
          hora: '07:42',
          valor: valor,
          origem: '99',
          automatica: true,
          status: status,
          kmIda: 4.2,
          kmDestino: 15.6,
          tempoMin: 25,
          paradas: 1,
        );

    test('rascunho com valor aguarda o fim, não o valor', () {
      final c = corrida(valor: 24.90);
      expect(rotuloStatusCorrida(c), contains('em andamento'));
      expect(rotuloStatusCorrida(c), contains('aguardando fim'));
      expect(rotuloStatusCorrida(c), isNot(contains('aguardando valor')));
      expect(statusAcessivelCorrida(c), contains('valor do card'));
    });

    test('rascunho sem valor e pendente-valor aguardam valor', () {
      expect(
        rotuloStatusCorrida(corrida(valor: 0)),
        contains('aguardando valor'),
      );
      expect(
        rotuloStatusCorrida(corrida(valor: 0, status: 'pendente-valor')),
        contains('aguardando valor'),
      );
    });
  });

  group('bairro nos formatos de endereço da 99', () {
    LeituraTela? ler(List<String> locais) =>
        interpretarTela('com.app99.driver', [
          'Corrida aceita',
          'A caminho do passageiro',
          'Valor R\$ 24,90',
          '4,2 km até o passageiro',
          'Viagem de 15,6 km • 25 min',
          '1 parada',
          ...locais,
          'Iniciar corrida',
        ]);

    test('endereço com CEP e sem UF preenche os dois bairros', () {
      final l = ler([
        'Rua das Palmeiras, 123 - Jardim Amanda, Hortolândia, '
            '13188-000',
        'Avenida Brasil, 900 - Centro, Campinas, 13010-000',
      ]);
      expect(l, isNotNull);
      expect(l!.bairroEmbarque, 'Jardim Amanda');
      expect(l.cidadeEmbarque, 'Hortolândia');
      expect(l.bairroDestino, 'Centro');
      expect(l.cidadeDestino, 'Campinas');
    });

    test('hífen no lugar da vírgula e cidade/UF', () {
      final l = ler([
        'Rua das Palmeiras, 123 - Jardim Amanda - Hortolândia',
        'Local: Centro, Campinas/SP',
      ]);
      expect(l!.bairroEmbarque, 'Jardim Amanda');
      expect(l.cidadeEmbarque, 'Hortolândia');
      expect(l.bairroDestino, 'Centro');
      expect(l.cidadeDestino, 'Campinas');
      expect(l.ufDestino, 'SP');
    });

    test('bairro com número no nome e país no fim', () {
      final l = ler([
        'Local: Jardim 31 de Março, Campinas, Brasil',
        'Local: Taquaral, Campinas - sp',
      ]);
      expect(l!.bairroEmbarque, 'Jardim 31 de Março');
      expect(l.cidadeEmbarque, 'Campinas');
      expect(l.bairroDestino, 'Taquaral');
      expect(l.ufDestino, 'SP');
    });

    test('rótulo sem UF entra; texto livre continua fora', () {
      final rotulada = ler([
        'Embarque: Jardim Amanda, Hortolândia',
        'Destino: Centro, Campinas',
      ]);
      expect(rotulada!.bairroEmbarque, 'Jardim Amanda');
      expect(rotulada.bairroDestino, 'Centro');

      final livre = ler(['Rocha Eterna, Meu Jesus']);
      expect(livre!.bairroEmbarque, '');
      expect(livre.bairroDestino, '');
    });

    test('rua e número nunca viram bairro', () {
      final l = ler(['Rua Secreta do Passageiro, 456 - Cambuí, Campinas - SP']);
      expect(l!.bairroEmbarque, 'Cambuí');
      expect(l.bairroEmbarque, isNot(contains('Secreta')));
      expect(l.bairroEmbarque, isNot(contains('456')));
    });
  });

  group('localização precisa rotulada (embarque/parada/destino)', () {
    test('Parada: vira bairro de parada, sem roubar destino', () {
      final l = interpretarTela('com.app99.driver', [
        'A caminho do destino',
        'Valor R\$ 24,90',
        'Viagem de 15,6 km • 25 min',
        '1 parada',
        'Parada: Taquaral, Campinas - SP',
        'Local: Centro, Campinas',
        'Encerrar corrida',
      ]);
      expect(l, isNotNull);
      expect(l!.bairrosParadas, ['Taquaral, Campinas - SP']);
      expect(l.paradas, 1);
      expect(l.bairroDestino, 'Centro');
    });

    test('embarque rotulado + local do card = destino do card', () {
      final l = interpretarTela('com.app99.driver', [
        'Corrida aceita',
        'Aguardando passageiro',
        'Valor R\$ 24,90',
        'Viagem de 15,6 km • 25 min',
        'Embarque: Jardim Amanda, Hortolândia - SP',
        'Local: Centro, Campinas',
        'Iniciar corrida',
      ]);
      expect(l!.bairroEmbarque, 'Jardim Amanda');
      expect(l.ufEmbarque, 'SP');
      expect(l.bairroDestino, 'Centro');
    });

    test('bairrosParadas no JSON e registro antigo sem o campo', () {
      const c = Corrida(
        data: '2026-12-30',
        hora: '07:42',
        valor: 24.90,
        origem: '99',
        bairrosParadas: ['Taquaral, Campinas - SP'],
      );
      final volta = Corrida.fromJson(c.toJson());
      expect(volta.bairrosParadas, ['Taquaral, Campinas - SP']);
      final antiga = Corrida.fromJson({
        'data': '2026-12-01',
        'hora': '08:00',
        'valor': 10.0,
      });
      expect(antiga.bairrosParadas, isEmpty);
    });

    test('completar UF preserva valorAmbiguo e paradas', () async {
      const c = Corrida(
        data: '2026-12-30',
        hora: '07:42',
        valor: 24.90,
        origem: '99',
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
        bairrosParadas: ['Taquaral, Campinas - SP'],
        valorAmbiguo: true,
      );
      final completa = await completarUfLocais(
        c,
        buscar: (_) async => [(distrito: 'Centro', cidadeUf: 'Campinas - SP')],
      );
      expect(completa.ufDestino, 'SP');
      expect(completa.valorAmbiguo, isTrue);
      expect(completa.bairrosParadas, ['Taquaral, Campinas - SP']);
    });

    test('texto da chave explica opt-in e nunca coordenada', () {
      final desligada = textoLocalizacaoPrecisaConta(
        ligada: false,
        permitida: false,
      );
      expect(desligada, contains('Desligada'));
      expect(desligada, contains('nunca a coordenada'));
      final ligada = textoLocalizacaoPrecisaConta(
        ligada: true,
        permitida: true,
      );
      expect(ligada, contains('embarque'));
      expect(ligada, contains('paradas'));
      expect(ligada, contains('desembarque'));
      expect(ligada, contains('monitoramento'));
      expect(ligada, contains('nunca é gravada'));
      final semPermissao = textoLocalizacaoPrecisaConta(
        ligada: true,
        permitida: false,
      );
      expect(semPermissao, contains('não liberou'));
    });
  });

  group('fluxo 07:42: rascunho com valor, final confirma/reajusta', () {
    // Fluxo real: valor/km/bairros nascem no card da oferta e
    // o aceite confirma; a tela do aceite nem mostra valor.
    List<EventoLeitura> eventos(String valorFinal) => [
      EventoLeitura(
        quando: DateTime(2026, 12, 30, 7, 41),
        pacote: 'com.app99.driver',
        textos: const [
          '99Pop',
          'R\$ 24,90',
          '8 min (4,2 km)',
          '25 min (15,6 km)',
          '1 parada',
          'Local: Jardim Amanda, Hortolândia',
          'Local: Centro, Campinas',
          'Aceitar',
          'Recusar',
        ],
      ),
      EventoLeitura(
        quando: DateTime(2026, 12, 30, 7, 42),
        pacote: 'com.app99.driver',
        textos: const [
          'Corrida aceita',
          'A caminho do passageiro',
          'Iniciar corrida',
        ],
      ),
      EventoLeitura(
        quando: DateTime(2026, 12, 30, 8, 11),
        pacote: 'com.app99.driver',
        textos: ['Corrida finalizada', 'Você ganhou R\$ $valorFinal', '25 min'],
      ),
    ];

    test('aceite nasce rascunho com valor e bairros', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: eventos('24,90').take(2).toList(),
      );
      final c = resultado.tocadas.single;
      expect(c.status, 'rascunho');
      expect(c.valor, 24.90);
      expect(c.kmIda, 4.2);
      expect(c.kmDestino, 15.6);
      expect(c.paradas, 1);
      expect(c.bairroEmbarque, 'Jardim Amanda');
      expect(c.bairroDestino, 'Centro');
      expect(rotuloStatusCorrida(c), contains('aguardando fim'));
      // Rascunho ainda fora do bruto confirmado.
      expect(c.valorConfirmado, 0);
    });

    test('final igual ao card confirma, sem reajuste', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: eventos('24,90'),
      );
      final c = resultado.tocadas.last;
      expect(c.status, 'fechada');
      expect(c.reajusteAConfirmar, isFalse);
      expect(c.valorConfirmado, 24.90);
    });

    test('final maior sem excesso é reajuste fora do bruto', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: eventos('26,40'),
      );
      final c = resultado.tocadas.last;
      expect(c.reajusteAConfirmar, isTrue);
      expect(c.valorConfirmado, 0);
      expect(rotuloStatusCorrida(c), contains('reajuste'));
    });
  });
}
