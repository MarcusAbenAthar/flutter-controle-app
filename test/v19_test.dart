import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v19 parser — telas reais prováveis', () {
    test('encerrada "Ganhos da viagem" com valor sem R\$', () {
      final l = interpretarTela('com.ubercab.driver', [
        'Ganhos da viagem',
        'Total da viagem: 31,20',
        '12,4 km',
        '28 min',
        'Avalie o passageiro',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.encerrada);
      expect(l.valor, closeTo(31.20, 0.001));
      expect(l.kmDestino, closeTo(12.4, 0.001));
    });

    test('aceita "Cheguei ao local" com distância em metros', () {
      final l = interpretarTela('com.taxis99.driver', [
        'Cheguei ao local',
        '850 m até o passageiro',
        'R\$ 18,90',
        'Iniciar',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.aceita);
      expect(l.kmIda, closeTo(0.85, 0.001));
      // v66: R$ solto em aceita e total do dia, nao valor.
      expect(l.valor, 0);
    });

    test('andamento com botão só "Finalizar"', () {
      final l = interpretarTela('com.ubercab.driver', [
        'A caminho do destino',
        'Finalizar',
        '6,2 km',
        '14 min',
      ]);
      expect(l!.fase, FaseCorrida.andamento);
      expect(l.kmDestino, closeTo(6.2, 0.001));
    });

    test('oferta é card pendente com valor/km (v40)', () {
      final l = interpretarTela('com.ubercab.driver', [
        'Nova solicitação',
        'R\$ 24,50',
        '8,0 km',
        'Aceitar',
        'Recusar',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, closeTo(24.50, 0.001));
    });

    test('valor pelado sem rótulo não vira ganho', () {
      // v40: frase forte de encerramento + km fecha tempo/fim,
      // mas número pelado continua não sendo valor.
      final l = interpretarTela('com.ubercab.driver', [
        'Corrida concluída',
        '31,20',
        '12,4 km',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.encerrada);
      expect(l.valor, 0);
    });
  });

  group('v19 aviso sem duplicar', () {
    Corrida corrida({double valor = 30, String status = 'rascunho'}) =>
        Corrida(
          data: '2026-12-23',
          hora: '10:00',
          valor: valor,
          origem: 'Uber',
          id: 'auto-1-Uber',
          automatica: true,
          status: status,
          kmDestino: 10,
          inicioMs: DateTime(2026, 12, 23, 10).millisecondsSinceEpoch,
          cycleId: 'ciclo-v19',
          captureId: 'captura-v19',
        );
    final agora = DateTime(2026, 12, 23, 10, 0, 30);

    test('corrida nova avisa', () {
      expect(deveAvisarAnotada(antes: null, depois: corrida(), agora: agora),
          isTrue);
    });

    test('atualização de rascunho sem fechar não repete aviso', () {
      expect(
          deveAvisarAnotada(
              antes: corrida(), depois: corrida(valor: 32), agora: agora),
          isFalse);
    });

    test('v75: encerramento silencioso não renotifica', () {
      final fechada = corrida(valor: 33.50, status: 'fechada');
      expect(deveAvisarAnotada(antes: corrida(), depois: fechada, agora: agora),
          isFalse);
      expect(deveAvisarAnotada(antes: fechada, depois: fechada, agora: agora),
          isFalse);
    });
  });

  group('v19 textos de feedback', () {
    test('textoCorridaAnotada com R\$/km e destino bairro/cidade', () {
      final texto = textoCorridaAnotada(const Corrida(
        data: '2026-12-23',
        hora: '10:00',
        valor: 30,
        origem: 'Uber',
        automatica: true,
        status: 'fechada',
        kmIda: 2,
        kmDestino: 10,
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
        ufDestino: 'SP',
      ));
      expect(texto, contains('R\$ 30,00'));
      expect(texto, contains('12,0 km'));
      expect(texto, contains('R\$ 2,50/km'));
      expect(texto, contains('Centro, Campinas/SP'));
    });

    test('resumoLeitor com última e total do dia', () {
      final resumo = resumoLeitor([
        const Corrida(
            data: '2026-12-23',
            hora: '09:10',
            valor: 20,
            origem: '99',
            automatica: true,
            status: 'fechada'),
        const Corrida(
            data: '2026-12-23',
            hora: '10:00',
            valor: 30,
            origem: 'Uber',
            automatica: true,
            status: 'fechada'),
        const Corrida(
            data: '2026-12-23', hora: '11:00', valor: 99, origem: 'Uber'),
      ], DateTime(2026, 12, 23, 12));
      expect(resumo, contains('Última anotada: Uber R\$ 30,00'));
      expect(resumo, contains('Hoje: 2 corridas'));
      expect(resumo, contains('R\$ 50,00'));
    });

    test('resumoLeitor vazio espera próxima corrida', () {
      expect(resumoLeitor(const [], DateTime(2026, 12, 23)),
          contains('Esperando'));
    });
  });

  group('v19 início/fim e horas em corrida', () {
    EventoLeitura ev(DateTime quando, List<String> textos) => EventoLeitura(
        quando: quando, pacote: 'com.taxis99.driver', textos: textos);

    test('aceite → encerramento grava início, fim e duração', () {
      final inicio = DateTime(2026, 12, 23, 6, 26);
      final fim = DateTime(2026, 12, 23, 7, 5);
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(inicio, ['A caminho do passageiro', '1,0 km', 'R\$ 22,00']),
        ev(DateTime(2026, 12, 23, 6, 40),
            ['A caminho do destino', 'Finalizar corrida', '7,0 km']),
        ev(fim, ['Corrida concluída', 'R\$ 22,00', '7,0 km']),
        // Reabrir a tela final não estica o fim.
        ev(DateTime(2026, 12, 23, 7, 20),
            ['Corrida concluída', 'R\$ 22,00', '7,0 km']),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.inicioMs, inicio.millisecondsSinceEpoch);
      expect(c.fimMs, fim.millisecondsSinceEpoch);
      expect(c.duracao, const Duration(minutes: 39));
      expect(formatarDuracao(c.duracao!), '39min');
    });

    test('sem fim detectado: duração null, mínima pela última tela', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(DateTime(2026, 12, 23, 6, 26),
            ['A caminho do passageiro', 'R\$ 22,00']),
        ev(DateTime(2026, 12, 23, 6, 50), [
          'A caminho do destino',
          'Finalizar corrida',
          '7,0 km',
          '15 min'
        ]),
      ]);
      final c = tocadas.single;
      expect(c.fimMs, 0);
      expect(c.duracao, isNull);
      expect(c.duracaoMinima, const Duration(minutes: 24));
    });

    test('horasEmCorrida soma só com fim e conta sem fim à parte', () {
      Corrida c(String hora, int iniMin, int fimMin) => Corrida(
            data: '2026-12-23',
            hora: hora,
            valor: 20,
            origem: '99',
            automatica: true,
            status: fimMin > 0 ? 'fechada' : 'rascunho',
            inicioMs:
                DateTime(2026, 12, 23, 6, iniMin).millisecondsSinceEpoch,
            fimMs: fimMin > 0
                ? DateTime(2026, 12, 23, 6, fimMin)
                    .millisecondsSinceEpoch
                : 0,
          );
      final r = horasEmCorrida(
          [c('06:00', 0, 30), c('07:00', 0, 0)], {'2026-12-23'});
      expect(r.total, const Duration(minutes: 30));
      expect(r.comDuracao, 1);
      expect(r.semFim, 1);
    });

    test('backup/sync: campos novos opcionais, antigo sem eles lê', () {
      final nova = Corrida(
        data: '2026-12-23',
        hora: '06:26',
        valor: 22,
        origem: '99',
        automatica: true,
        inicioMs: 123456789,
        fimMs: 123456789 + 39 * 60000,
        atualizadaMs: 123456789 + 39 * 60000,
      );
      final volta = Corrida.fromJson(nova.toJson());
      expect(volta.inicioMs, nova.inicioMs);
      expect(volta.duracao, const Duration(minutes: 39));
      final antiga = Corrida.fromJson(const {
        'data': '2026-12-20',
        'hora': '10:00',
        'valor': 30.0,
        'origem': 'Uber',
        'automatica': true,
      });
      expect(antiga.inicioMs, 0);
      expect(antiga.duracao, isNull);
    });
  });
}
