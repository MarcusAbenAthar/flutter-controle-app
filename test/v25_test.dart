import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v25: pacote real da 99 e com.app99.driver (nao com.taxis99.driver,
/// que estava na lista desde a v14 e nunca casou na rua); heartbeat
/// persistido decide "conectado de verdade".
void main() {
  group('pacote real da 99 (v25)', () {
    test('appDoPacote reconhece com.app99.driver e os antigos', () {
      expect(appDoPacote('com.app99.driver'), '99');
      expect(appDoPacote('com.taxis99.driver'), '99');
      expect(appDoPacote('com.didiglobal.driver'), '99');
      expect(appDoPacote('com.ubercab.driver'), 'Uber');
      expect(appDoPacote('com.miui.home'), isNull);
    });

    test('tela aceita da 99 (com.app99.driver) vira registro', () {
      final r = processarEventosLeitura(existentes: const [], eventos: [
        EventoLeitura(
            quando: DateTime(2026, 12, 23, 11, 30),
            pacote: 'com.app99.driver',
            textos: const [
              'A caminho do passageiro',
              'R\$ 18,50',
              '1,2 km até o passageiro',
              '6,0 km',
              '14 min',
            ]),
      ]);
      expect(r, hasLength(1));
      expect(r.single.origem, '99');
      // v66: R$ solto em aceita e total do dia; registro
    // nasce pendente de valor.
    expect(r.single.valor, 0);
    });

    test('com.taxis99.driver continua aceito', () {
      final l = interpretarTela('com.taxis99.driver', const [
        'A caminho do passageiro',
        'R\$ 18,50',
        '6,0 km',
        '14 min',
      ]);
      expect(l, isNotNull);
      expect(l!.app, '99');
    });
  });

  group('heartbeat / conectado de verdade (v25)', () {
    final agora = DateTime(2026, 12, 23, 15, 7);
    EstadoLeitor estado({DateTime? heartbeat, DateTime? ultimo}) =>
        EstadoLeitor(
          servicoAtivo: true,
          servicoConectado: true,
          monitoramentoLigado: true,
          heartbeat: heartbeat,
          ultimoEvento: ultimo,
        );

    test('heartbeat recente = conectado e recebendo', () {
      final e = estado(heartbeat: agora.subtract(const Duration(seconds: 40)));
      expect(e.conectadoDeVerdade(agora), isTrue);
      expect(textoSinalVida(e, agora), contains('nenhum evento Uber/99'));
    });

    test('heartbeat velho (forcar parada) = sem sinal desde HH:MM', () {
      final e = estado(
          heartbeat: DateTime(2026, 12, 23, 12, 27, 37),
          ultimo: DateTime(2026, 12, 23, 12, 27, 37));
      expect(e.conectadoDeVerdade(agora), isFalse);
      expect(e.habilitadoSemSinal(agora), isTrue);
      final texto = textoSinalVida(e, agora);
      expect(texto, contains('sem sinal desde hoje às 12:27:37'));
      expect(texto, contains('Não force a parada'));
      expect(texto, contains('religue o serviço uma vez'));
    });

    test('evento recente prova vida mesmo sem heartbeat novo', () {
      final e = estado(
          heartbeat: DateTime(2026, 12, 23, 12),
          ultimo: agora.subtract(const Duration(minutes: 1)));
      expect(e.conectadoDeVerdade(agora), isTrue);
    });

    test('contadores mostram ultimo evento por app', () {
      final e = EstadoLeitor(
        contEventos: 10,
        contUber: 3,
        cont99: 7,
        ultimoEventoUber: DateTime(2026, 12, 23, 14, 50),
        ultimoEvento99: DateTime(2026, 12, 23, 15, 1),
      );
      final texto = textoContadores(e, agora);
      expect(texto, contains('Último evento Uber: hoje às 14:50:00'));
      expect(texto, contains('99: hoje às 15:01:00'));
    });

    test('mapa nativo v25 traz heartbeat e ultimo por app', () {
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'servicoConectado': false,
        'heartbeatMs': DateTime(2026, 12, 23, 15, 6)
            .millisecondsSinceEpoch,
        'ultimoEvento99Ms': DateTime(2026, 12, 23, 15, 1)
            .millisecondsSinceEpoch,
        'ultimoEventoPacote': 'com.app99.driver',
      });
      expect(e.heartbeat, DateTime(2026, 12, 23, 15, 6));
      expect(e.ultimoEvento99, DateTime(2026, 12, 23, 15, 1));
      expect(e.ultimoEventoApp, '99');
      expect(e.conectadoDeVerdade(agora), isTrue);
    });
  });
}
