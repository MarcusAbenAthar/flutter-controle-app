import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regressão do teste real de 23/12 (v19): cortina de notificações
/// sobre a Uber gerou "Corrida anotada: Uber • → Rocha Eterna, Meu
/// Jesus" (título de música do Spotify como destino) e registro
/// "Uber R$ 0,00"; log com tendências "+R$ 2", status compartilhado
/// e a própria notificação do leitor, tudo [sem-fase].
void main() {
  EventoLeitura ev(String pacote, List<String> textos,
          [DateTime? quando]) =>
      EventoLeitura(
          quando: quando ?? DateTime(2026, 12, 23, 6, 59),
          pacote: pacote,
          textos: textos);

  group('v20 lixo do teste real não vira registro nem aviso', () {
    test('título de música não é fase nem destino', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            'Rocha Eterna, Meu Jesus',
            'Embarque',
            'Coleta',
          ]),
          isNull);
      // Mesmo numa tela aceita válida, sem UF não vira destino.
      final l = interpretarTela('com.ubercab.driver', [
        'A caminho do passageiro',
        'R\$ 20,00',
        '2,0 km até o passageiro',
        'Rocha Eterna, Meu Jesus',
      ]);
      expect(l, isNotNull);
      expect(l!.bairroDestino, isEmpty);
      expect(l.cidadeDestino, isEmpty);
    });

    test('tendências de ganhos "+R\$ 2" ignorada', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            'Tendências de ganhos',
            '+R\$ 2',
            '1-3 min',
          ]),
          isNull);
      expect(
          processarEventosLeitura(existentes: const [], eventos: [
            ev('com.ubercab.driver',
                ['Tendências de ganhos', '+R\$ 2', '1-3 min']),
          ]),
          isEmpty);
    });

    test('própria notificação do leitor nunca é lida', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            'Leitor de corridas ativo',
            'Esperando a próxima corrida aceita na Uber/99.',
            'Finalizar',
            'R\$ 30,00',
          ]),
          isNull);
    });

    test('status compartilhado ignorado', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            'Status da viagem compartilhado com Amor.',
            'R\$ 30,00',
            'Finalizar corrida',
          ]),
          isNull);
    });

    test('outro app (Spotify) nem entra', () {
      expect(
          interpretarTela('com.spotify.music', [
            'Rocha Eterna, Meu Jesus',
            'A caminho do passageiro',
            'R\$ 20,00',
          ]),
          isNull);
    });

    test('sem valor: v21 anota pendente, nunca R\$ 0,00 válido', () {
      // Log real 23/12 8h26: a Uber não mostra valor durante a
      // corrida. Fase forte + km/tempo anota sem valor e, ao
      // encerrar sem captura, fica pendente fora do bruto.
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev('com.ubercab.driver',
            ['A caminho do destino', 'Finalizar', '6,2 km', '14 min']),
        ev('com.ubercab.driver',
            ['Corrida concluída', '12,4 km', '28 min'],
            DateTime(2026, 12, 23, 7, 5)),
      ]);
      expect(tocadas, hasLength(1));
      expect(tocadas.single.valor, 0);
      expect(tocadas.single.valorPendente, isTrue);
      expect(textoCorridaAnotada(tocadas.single),
          contains('valor do card não capturado — conferir'));
    });

    test('fase fraca isolada com valor não anota', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            'Embarque',
            'Coleta',
            'R\$ 20,00',
          ]),
          isNull);
    });

    test('resumo ignora registro zerado antigo', () {
      final resumo = resumoLeitor([
        const Corrida(
            data: '2026-12-23',
            hora: '07:19',
            valor: 0,
            origem: 'Uber',
            automatica: true),
      ], DateTime(2026, 12, 23, 8));
      expect(resumo, contains('Esperando'));
      expect(resumo, isNot(contains('R\$ 0,00')));
    });
  });

  group('v20 corrida válida continua registrando', () {
    test('aceita Uber com valor/km grava início', () {
      final inicio = DateTime(2026, 12, 23, 7, 30);
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(
            'com.ubercab.driver',
            [
              'A caminho do passageiro',
              'Ganho estimado R\$ 24,50',
              '2,3 km até o passageiro',
              'Viagem de 11,8 km • 22 min',
              'Jardim Amanda, Hortolândia - SP',
              'Centro, Campinas - SP',
              'Iniciar corrida',
            ],
            inicio),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.valor, 24.50);
      expect(c.kmIda, 2.3);
      expect(c.inicioMs, inicio.millisecondsSinceEpoch);
      expect(c.cidadeDestino, 'Campinas');
      expect(c.ufDestino, 'SP');
    });

    test('99 aceita → encerrada grava fim e duração', () {
      final inicio = DateTime(2026, 12, 23, 8, 0);
      final fim = DateTime(2026, 12, 23, 8, 25);
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev('com.taxis99.driver',
            ['Cheguei ao local', '850 m até o passageiro', 'R\$ 18,90'],
            inicio),
        // Andamento sem valor atualiza a corrida já anotada.
        ev('com.taxis99.driver',
            ['A caminho do destino', 'Finalizar corrida', '7,0 km', '15 min'],
            DateTime(2026, 12, 23, 8, 10)),
        ev('com.taxis99.driver',
            ['Corrida concluída', 'Você ganhou R\$ 19,40', '7,0 km'], fim),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.valor, 19.40);
      expect(c.status, 'fechada');
      expect(c.duracao, const Duration(minutes: 25));
    });

    test('destino só com bairro/cidade/UF validado', () {
      final comUf = interpretarTela('com.ubercab.driver', [
        'Corrida concluída',
        'Você ganhou R\$ 31,20',
        'Taquaral, Campinas - SP',
      ]);
      expect(comUf!.bairroDestino, 'Taquaral');
      final ufInvalida = interpretarTela('com.ubercab.driver', [
        'Corrida concluída',
        'Você ganhou R\$ 31,20',
        'Rocha Eterna, Meu Jesus - XX',
      ]);
      expect(ufInvalida!.bairroDestino, isEmpty);
    });
  });

  group('v20 Uber e 99 online ao mesmo tempo', () {
    test('aceita na 99 + Uber em espera/tendências: só a 99 anota', () {
      final inicio = DateTime(2026, 12, 23, 9, 0);
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev('com.ubercab.driver',
            ['Tendências de ganhos', '+R\$ 2', '1-3 min'], inicio),
        ev('com.taxis99.driver',
            ['A caminho do passageiro', 'R\$ 21,00', '1,5 km até o passageiro'],
            inicio.add(const Duration(minutes: 1))),
        // Uber continua online em espera durante a corrida da 99.
        ev('com.ubercab.driver', ['Você está online', 'Aguardando corridas'],
            inicio.add(const Duration(minutes: 5))),
        ev('com.taxis99.driver',
            ['Corrida concluída', 'Você ganhou R\$ 21,00', '6,0 km'],
            inicio.add(const Duration(minutes: 20))),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.origem, '99');
      expect(c.valor, 21.00);
      expect(c.inicioMs,
          inicio.add(const Duration(minutes: 1)).millisecondsSinceEpoch);
      expect(c.duracao, const Duration(minutes: 19));
    });

    test('aceita na Uber + oferta na 99: oferta não anota nem mistura', () {
      final inicio = DateTime(2026, 12, 23, 10, 0);
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev('com.ubercab.driver',
            ['A caminho do passageiro', 'R\$ 27,50', '2,0 km até o passageiro'],
            inicio),
        ev('com.taxis99.driver',
            ['Nova solicitação', 'R\$ 15,00', '4,0 km', 'Aceitar', 'Recusar'],
            inicio.add(const Duration(minutes: 3))),
        ev('com.ubercab.driver',
            ['A caminho do destino', 'Finalizar corrida', '9,0 km', '18 min'],
            inicio.add(const Duration(minutes: 8))),
        ev('com.ubercab.driver',
            ['Corrida concluída', 'Você ganhou R\$ 27,50', '9,0 km'],
            inicio.add(const Duration(minutes: 18))),
      ]);
      expect(tocadas, hasLength(1));
      expect(tocadas.single.origem, 'Uber');
      expect(tocadas.single.valor, 27.50);
      expect(tocadas.single.duracao, const Duration(minutes: 18));
    });

    test('troca de app no meio: fim da Uber não fecha corrida da 99', () {
      final inicio = DateTime(2026, 12, 23, 11, 0);
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev('com.taxis99.driver',
            ['A caminho do passageiro', 'R\$ 19,00', '1,0 km até o passageiro'],
            inicio),
        // Ele abre a Uber no meio (online, sem corrida) e volta pra 99.
        ev('com.ubercab.driver', ['Você está online', 'Ganhos de hoje'],
            inicio.add(const Duration(minutes: 4))),
        ev('com.taxis99.driver',
            ['A caminho do destino', 'Finalizar corrida', '5,5 km', '12 min'],
            inicio.add(const Duration(minutes: 9))),
        ev('com.taxis99.driver',
            ['Corrida concluída', 'Você ganhou R\$ 19,00', '5,5 km'],
            inicio.add(const Duration(minutes: 14))),
        // Corrida seguinte é na Uber: registro separado, app certo.
        ev('com.ubercab.driver',
            ['A caminho do passageiro', 'R\$ 32,00', '3,0 km até o passageiro'],
            inicio.add(const Duration(minutes: 20))),
        ev('com.ubercab.driver',
            ['Corrida concluída', 'Você ganhou R\$ 32,00', '10,0 km'],
            inicio.add(const Duration(minutes: 45))),
      ]);
      expect(tocadas, hasLength(2));
      final c99 = tocadas.firstWhere((c) => c.origem == '99');
      final cUber = tocadas.firstWhere((c) => c.origem == 'Uber');
      expect(c99.duracao, const Duration(minutes: 14));
      expect(cUber.duracao, const Duration(minutes: 25));
      expect(c99.valor, 19.00);
      expect(cUber.valor, 32.00);
    });
  });
}
