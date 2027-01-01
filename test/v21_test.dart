import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v21 — log real do Marcus, 23/12 8h26: duas corridas Uber de
/// verdade vieram todas [sem-fase] porque a tela durante a
/// corrida não mostra valor (só categoria/km/min e sinais de
/// fase) e o parser exigia R$ > 0. E "Destino de NOME" vazava
/// o nome do passageiro no log. Fixture com textos mascarados,
/// sem nomes reais.
void main() {
  EventoLeitura ev(List<String> textos, DateTime quando,
          [String pacote = 'com.ubercab.driver']) =>
      EventoLeitura(quando: quando, pacote: pacote, textos: textos);
  DateTime t(int h, int m, [int s = 0]) => DateTime(2026, 12, 23, h, m, s);

  List<EventoLeitura> corridasReais() => [
        // Corrida 1 Comfort: deslocamento ~07:36.
        ev(['Entrega ⸱ Comfort', 'Solicitações pausadas', '1,2 km', '3 min'],
            t(7, 36)),
        ev(['Aguardando usuário', 'Entrega ⸱ Comfort'], t(7, 38, 36)),
        // Embarque ~07:39:45: 19 min, 8 km até o destino.
        ev([
          'Destino de [nome]',
          'Entrega ⸱ Comfort',
          'Solicitações pausadas',
          '8 km',
          '19 min'
        ], t(7, 39, 45)),
        ev(['Destino de [nome]', 'Entrega ⸱ Comfort', '0 km', '0 min'],
            t(7, 59, 41)),
        ev(['Como foi a viagem?', 'Entrega ⸱ Comfort'], t(8, 0, 32)),
        // Corrida 2 UberX logo em seguida: deslocamento 08:01.
        ev(['UberX', 'Solicitações pausadas', '0,8 km', '2 min'], t(8, 1)),
        ev(['Aguardando usuário', 'UberX'], t(8, 5, 30)),
        ev(['Destino de [nome]', 'UberX', '5,3 km', '12 min'], t(8, 5, 44)),
        ev(['Como foi a viagem?', 'UberX'], t(8, 19, 12)),
        // Lixo conhecido continua fora.
        ev(['Tendências de ganhos', '+R\$ 2', '1-3 min'], t(8, 20)),
      ];

  group('v21 corridas reais do log', () {
    test('2 registros, categoria/km/início/fim/duração, zero lixo', () {
      final tocadas =
          processarEventosLeitura(existentes: const [], eventos: corridasReais());
      expect(tocadas, hasLength(2));
      final c1 = tocadas[0], c2 = tocadas[1];
      expect(c1.origem, 'Uber');
      expect(c1.categoria, 'Comfort');
      expect(c1.kmDestino, 8.0);
      expect(c1.inicioMs, t(7, 36).millisecondsSinceEpoch);
      expect(c1.fimMs, t(8, 0, 32).millisecondsSinceEpoch);
      expect(c1.duracao, const Duration(minutes: 24, seconds: 32));
      expect(c2.categoria, 'UberX');
      expect(c2.kmDestino, 5.3);
      expect(c2.inicioMs, t(8, 1).millisecondsSinceEpoch);
      expect(c2.fimMs, t(8, 19, 12).millisecondsSinceEpoch);
      expect(c2.duracao, const Duration(minutes: 18, seconds: 12));
      // Sem valor capturado: pendente, nunca R$ 0,00 válido.
      for (final c in tocadas) {
        expect(c.valor, 0);
        expect(c.valorPendente, isTrue);
        expect(textoCorridaAnotada(c),
            contains('valor do card não capturado — conferir'));
        expect(textoCorridaAnotada(c), isNot(contains('R\$ 0,00')));
      }
      final horas = horasEmCorrida(tocadas, {'2026-12-23'});
      expect(horas.comDuracao, 2);
      expect(horas.total, const Duration(minutes: 42, seconds: 44));
    });

    test('valor na tela de ganhos pós-corrida fecha o registro', () {
      final eventos = corridasReais()
        ..insert(
            5,
            ev(['Última viagem', 'R\$ 32,40', 'Viagens concluídas: 1'],
                t(8, 0, 50)));
      final tocadas =
          processarEventosLeitura(existentes: const [], eventos: eventos);
      expect(tocadas, hasLength(2));
      expect(tocadas[0].valor, 32.40);
      expect(tocadas[0].status, 'fechada');
      expect(tocadas[0].fimMs, t(8, 0, 32).millisecondsSinceEpoch);
      expect(tocadas[1].valorPendente, isTrue);
    });

    test('total do dia na tela de ganhos não vira valor da corrida', () {
      final l = interpretarTela('com.ubercab.driver',
          ['Última viagem', 'Ganhos de hoje R\$ 210,00']);
      expect(l, isNotNull);
      expect(l!.valor, 0);
    });

    test('aviso sem valor declara ausência do card, nunca R\$ 0,00', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Entrega ⸱ Comfort', 'Solicitações pausadas', '1,2 km', '3 min'],
            t(7, 36)),
      ]);
      expect(tocadas, hasLength(1));
      expect(
          deveAvisarAnotada(
              antes: null, depois: tocadas.single, agora: t(7, 36, 30)),
          isTrue);
      expect(textoCorridaAnotada(tocadas.single),
          contains('valor do card não capturado — conferir'));
    });
  });

  group('v21 privacidade: nome mascarado na origem', () {
    test('"Destino de NOME" nunca aparece mascarado nem no registro', () {
      expect(mascararLinha('Destino de Fulano'), 'Destino de [nome]');
      expect(mascararLinha('destino de Fulano Silva'), 'Destino de [nome]');
      expect(mascararLinha('Status compartilhado com Fulano'),
          isNot(contains('Fulano')));
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Destino de Fulano', 'UberX', '5,3 km', '12 min'], t(8, 5, 44)),
        ev(['Como foi a viagem?', 'UberX'], t(8, 19, 12)),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.bairroDestino, isNot(contains('Fulano')));
      expect(textoCorridaAnotada(c), isNot(contains('Fulano')));
      expect(c.toJson().toString(), isNot(contains('Fulano')));
    });
  });

  group('v21 migração do registro lixo', () {
    test('fixture exata do print é lixo; manual e pendente válido não', () {
      final lixo = Corrida(
        data: '2026-12-23',
        hora: '07:18',
        valor: 0,
        origem: 'Uber',
        automatica: true,
        status: 'fechada',
        bairroDestino: 'Rocha Eterna',
        cidadeDestino: 'Meu Jesus',
        inicioMs: t(7, 18).millisecondsSinceEpoch,
        fimMs: t(7, 18).millisecondsSinceEpoch,
      );
      expect(ehRegistroLixo(lixo), isTrue);
      // Manual zerado não é apagado.
      expect(
          ehRegistroLixo(const Corrida(
              data: '2026-12-23', hora: '07:18', valor: 0, origem: 'Uber')),
          isFalse);
      // Pendente de valor válido da v21 (km/duração/categoria).
      expect(
          ehRegistroLixo(Corrida(
            data: '2026-12-23',
            hora: '07:36',
            valor: 0,
            origem: 'Uber',
            categoria: 'Comfort',
            automatica: true,
            status: 'pendente-valor',
            kmDestino: 8,
            inicioMs: t(7, 36).millisecondsSinceEpoch,
            fimMs: t(8, 0, 32).millisecondsSinceEpoch,
          )),
          isFalse);
      // Corrida válida com valor nunca é lixo.
      expect(
          ehRegistroLixo(const Corrida(
              data: '2026-12-23',
              hora: '07:18',
              valor: 25,
              origem: 'Uber',
              automatica: true)),
          isFalse);
    });
  });

  group('v21 Uber e 99 simultâneos sem valor', () {
    test('99 em corrida + Uber em espera: só a 99 anota', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Aguardando passageiro', '99Pop', '0,5 km', '2 min'], t(9, 0),
            'com.taxis99.driver'),
        ev(['Você está online', 'Aguardando corridas'], t(9, 2)),
        ev(['A caminho do destino', 'Finalizar corrida', '6,0 km', '14 min'],
            t(9, 5), 'com.taxis99.driver'),
        ev(['Corrida finalizada', 'Ganhos da corrida R\$ 19,80'], t(9, 19),
            'com.taxis99.driver'),
      ]);
      expect(tocadas, hasLength(1));
      expect(tocadas.single.origem, '99');
      expect(tocadas.single.categoria, '99Pop');
      expect(tocadas.single.valor, 19.80);
      expect(tocadas.single.duracao, const Duration(minutes: 19));
    });
  });
}
