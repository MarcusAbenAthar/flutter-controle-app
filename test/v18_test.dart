import 'package:controle/models/lancamento.dart';
import 'package:controle/services/comandos.dart';
import 'package:controle/services/voz_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v18 — consultas de histórico por voz', () {
    test('"quanto eu fiz ontem?" → consulta ontem (não lança)', () {
      final c = interpretarComando('quanto eu fiz ontem?');
      expect(c.tipo, TipoComandoVoz.consultaPeriodo);
      expect(c.periodo, PeriodoConsulta.ontem);
      expect(c.valor, isNull);
    });

    test('variações de verbo e período', () {
      final casos = <String, PeriodoConsulta>{
        'quanto fiz hoje?': PeriodoConsulta.hoje,
        'quanto eu ganhei ontem': PeriodoConsulta.ontem,
        'quanto faturei essa semana?': PeriodoConsulta.cicloAtual,
        'quanto rendeu semana passada': PeriodoConsulta.cicloAnterior,
        'deu quanto esse mês?': PeriodoConsulta.mesAtual,
        'quanto fiz mês passado': PeriodoConsulta.mesAnterior,
        'quanto eu fiz nesse ciclo': PeriodoConsulta.cicloAtual,
        'resumo de ontem': PeriodoConsulta.ontem,
        'como foi ontem?': PeriodoConsulta.ontem,
        'quanto tá hoje': PeriodoConsulta.hoje,
      };
      casos.forEach((frase, periodo) {
        final c = interpretarComando(frase);
        expect(c.periodo, periodo, reason: frase);
        expect(
            c.tipo,
            periodo == PeriodoConsulta.hoje
                ? TipoComandoVoz.resumoHoje
                : TipoComandoVoz.consultaPeriodo,
            reason: frase);
      });
    });

    test('consulta com número na frase não vira lançamento', () {
      final c = interpretarComando('quanto eu fiz ontem, foi 500?');
      expect(c.tipo, TipoComandoVoz.consultaPeriodo);
      expect(c.valor, isNull);
    });

    test('lançamento continua lançamento', () {
      expect(interpretarComando('fiz 50 agora').tipo,
          TipoComandoVoz.lancarCorrida);
      expect(interpretarComando('ganhei 43 e 18 no Uber').valor,
          closeTo(43.18, 0.001));
      expect(interpretarComando('pingou 30 na 99').tipo,
          TipoComandoVoz.lancarCorrida);
      expect(interpretarComando('particular de 80').origem, 'Particular');
    });
  });

  group('v18 — sinônimos novos', () {
    test('despesa e combustível', () {
      var c = interpretarComando('gastei 90 de combustível');
      expect(c.tipo, TipoComandoVoz.lancarDespesa);
      expect(c.categoria, 'combustivel');
      expect(c.valor, closeTo(90, 0.001));

      c = interpretarComando('abasteci 120 de etanol');
      expect(c.categoria, 'combustivel');
      expect(c.valor, closeTo(120, 0.001));

      c = interpretarComando('paguei 35 no almoço');
      expect(c.categoria, 'alimentacao');
      expect(c.valor, closeTo(35, 0.001));

      c = interpretarComando('despesa de 20');
      expect(c.categoria, 'outros');
    });

    test('gasto sem valor não inventa lançamento', () {
      expect(interpretarComando('gastei com combustível').tipo,
          TipoComandoVoz.desconhecido);
    });

    test('meta, desfazer, fechar dia, copiloto', () {
      expect(interpretarComando('quanto falta pra meta?').tipo,
          TipoComandoVoz.consultaMeta);
      expect(interpretarComando('bati a meta?').tipo,
          TipoComandoVoz.consultaMeta);
      expect(interpretarComando('desfaz').tipo, TipoComandoVoz.desfazer);
      expect(interpretarComando('apaga a última corrida').tipo,
          TipoComandoVoz.desfazer);
      expect(interpretarComando('rodei 377 km').tipo,
          TipoComandoVoz.fecharDia);
      expect(interpretarComando('rodei 377 km').kmFinal,
          closeTo(377, 0.001));
      expect(interpretarComando('como tô?').tipo, TipoComandoVoz.copiloto);
      // "apaga" sozinho continua sendo cancelar a confirmação.
      expect(interpretarComando('apaga').tipo, TipoComandoVoz.cancelar);
    });
  });

  group('v18 — resumirPeriodo no modelo aprovado', () {
    // Terça 2026-12-22: ciclo atual ter 22 a dom 27, pagamento seg 28.
    const hoje = '2026-12-22';
    const config = ConfigMotorista();
    final dias = [
      // ontem (segunda, dia de pagamento do ciclo passado)
      const Lancamento(
          data: '2026-12-21', bruto: 400, km: 200, combustivel: 80, bonus: 50),
      // hoje, dia 1 do ciclo
      const Lancamento(data: '2026-12-22', bruto: 300, km: 150),
      // domingo do ciclo passado (último dia de trabalho anterior)
      const Lancamento(data: '2026-12-20', bruto: 500, km: 250),
      // mês passado
      const Lancamento(data: '2026-11-10', bruto: 1000, km: 500),
    ];

    test('ontem: apps, particular, líquido, km e R\$/km só apps', () {
      final r = resumirPeriodo(dias, config, PeriodoConsulta.ontem, hoje);
      expect(r, contains('Ontem'));
      expect(r, contains('400'));
      expect(r, contains('50'));
      expect(r, contains('370')); // 400+50-80 líquido
      expect(r, contains('200 km'));
      expect(r, contains('2,00')); // 400/200, particular fora
    });

    test('ontem sem lançamento diz isso, sem inventar', () {
      final r = resumirPeriodo(
          const [], config, PeriodoConsulta.ontem, hoje);
      expect(r, 'Ontem não tem lançamento registrado.');
    });

    test('ciclo atual é terça a domingo e só pega o ciclo', () {
      final r =
          resumirPeriodo(dias, config, PeriodoConsulta.cicloAtual, hoje);
      expect(r, contains('de terça a domingo'));
      expect(r, contains('300'));
      expect(r, isNot(contains('500')));
    });

    test('ciclo anterior pega o domingo passado, não a segunda', () {
      final r =
          resumirPeriodo(dias, config, PeriodoConsulta.cicloAnterior, hoje);
      expect(r, contains('ciclo passado'));
      expect(r, contains('500'));
      expect(r, isNot(contains('400')));
    });

    test('mês passado e mês atual', () {
      expect(
          resumirPeriodo(dias, config, PeriodoConsulta.mesAnterior, hoje),
          contains('1.000'));
      final atual =
          resumirPeriodo(dias, config, PeriodoConsulta.mesAtual, hoje);
      expect(atual, contains('1.200')); // 400+300+500 apps em dezembro
    });
  });

  group('v18 ampliada — métricas e períodos', () {
    test('anteontem e dia da semana', () {
      var c = interpretarComando('quanto fiz anteontem?');
      expect(c.periodo, PeriodoConsulta.anteontem);
      c = interpretarComando('quanto fiz na sexta?');
      expect(c.periodo, PeriodoConsulta.diaSemana);
      expect(c.diaSemana, DateTime.friday);
    });

    test('km, R\$/km, gastos, corridas, média', () {
      expect(interpretarComando('quantos km rodei ontem?').metrica,
          MetricaConsulta.km);
      expect(interpretarComando('quanto tá meu km essa semana?').metrica,
          MetricaConsulta.rsKm);
      expect(
          interpretarComando('quanto gastei de combustível esse mês?')
              .metrica,
          MetricaConsulta.combustivel);
      expect(interpretarComando('quantas corridas fiz hoje?').metrica,
          MetricaConsulta.corridas);
      expect(interpretarComando('qual minha média por dia no ciclo?').metrica,
          MetricaConsulta.mediaDia);
      expect(interpretarComando('quanto sobrou ontem?').metrica,
          MetricaConsulta.liquido);
    });

    test('pagamento, comparativo, projeção, balanço', () {
      expect(interpretarComando('quando é o pagamento?').metrica,
          MetricaConsulta.pagamento);
      expect(interpretarComando('quanto falta pra fatura?').metrica,
          MetricaConsulta.pagamento);
      expect(
          interpretarComando('tô melhor que semana passada?').metrica,
          MetricaConsulta.comparativo);
      expect(interpretarComando('se continuar assim, fecho com quanto?')
          .metrica, MetricaConsulta.projecao);
      expect(interpretarComando('balanço').tipo, TipoComandoVoz.copiloto);
      expect(interpretarComando('resumo').tipo, TipoComandoVoz.copiloto);
    });

    test('corrigir último e odômetro', () {
      final c = interpretarComando('corrige o último pra 50');
      expect(c.tipo, TipoComandoVoz.corrigirUltimo);
      expect(c.valor, closeTo(50, 0.001));
      expect(interpretarComando('odômetro 377').tipo,
          TipoComandoVoz.fecharDia);
    });

    test('respostas por métrica', () {
      const hoje = '2026-12-22';
      const config = ConfigMotorista();
      final dias = [
        const Lancamento(
            data: '2026-12-21',
            bruto: 400,
            km: 200,
            combustivel: 80,
            alimentacao: 30,
            bonus: 50),
        const Lancamento(data: '2026-12-22', bruto: 300, km: 150),
      ];
      expect(
          resumirPeriodo(dias, config, PeriodoConsulta.ontem, hoje,
              metrica: MetricaConsulta.km),
          contains('200 km'));
      expect(
          resumirPeriodo(dias, config, PeriodoConsulta.ontem, hoje,
              metrica: MetricaConsulta.gastos),
          contains('110'));
      expect(
          resumirPeriodo(dias, config, PeriodoConsulta.hoje, hoje,
              metrica: MetricaConsulta.corridas, qtdCorridasPeriodo: 7),
          contains('7 corridas'));
      final pag = resumirPeriodo(
          dias, config, PeriodoConsulta.cicloAtual, hoje,
          metrica: MetricaConsulta.pagamento);
      expect(pag, contains('Pagamento em 6 dias'));
      expect(pag, contains('segunda 28/12'));
      final proj = resumirPeriodo(
          dias, config, PeriodoConsulta.cicloAtual, hoje,
          metrica: MetricaConsulta.projecao);
      // v30: 1 dia trabalhado não projeta fechamento.
      expect(proj, contains('Base fraca pra projetar'));
      expect(proj, contains('não saldo em conta'));
      final comp = resumirPeriodo(
          dias, config, PeriodoConsulta.cicloAtual, hoje,
          metrica: MetricaConsulta.comparativo);
      expect(comp, contains('ciclo passado'));
    });
  });
}
