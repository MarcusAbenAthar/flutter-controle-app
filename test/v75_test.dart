import 'package:controle/models/lancamento.dart';
import 'package:controle/services/exportacao_csv.dart';
import 'package:controle/services/mapeamento_bairros.dart';
import 'package:controle/services/orcamento.dart';
import 'package:controle/services/relatorios.dart';
import 'package:controle/services/repository.dart';
import 'package:controle/widgets/graficos.dart';
import 'package:flutter_test/flutter_test.dart';

Corrida corrida(
  String status, {
  double valor = 50,
  bool reajuste = false,
  bool ocr = false,
  String origem = 'Uber',
  String data = '2026-12-28',
}) => Corrida(
  data: data,
  hora: '10:00',
  valor: valor,
  origem: origem,
  status: status,
  kmIda: 2,
  kmDestino: 8,
  reajusteAConfirmar: reajuste,
  valorLidoDaTela: ocr,
);

void main() {
  group('regra única de confirmado (bloqueador)', () {
    test('só fechada sem flag confirma; todo o resto fora', () {
      expect(corrida('fechada').confirmado, isTrue);
      expect(corrida('fechada').valorConfirmado, 50);
      expect(corrida('fechada').kmConfirmado, 10);
      for (final status in [
        'rascunho',
        'pendente-valor',
        'em-andamento',
        'agendada',
        'agendada-vencida',
        'cancelada',
        'status-desconhecido',
      ]) {
        final c = corrida(status);
        expect(c.confirmado, isFalse, reason: status);
        expect(c.valorConfirmado, 0, reason: status);
        expect(c.kmConfirmado, 0, reason: status);
      }
      expect(corrida('fechada', reajuste: true).valorConfirmado, 0);
      expect(corrida('fechada', ocr: true).valorConfirmado, 0);
      // Confirmada de valor zero continua confirmada (estado,
      // não valor > 0).
      expect(corrida('fechada', valor: 0).confirmado, isTrue);
    });

    test('migração tira o legado consolidado sem dupla contagem', () {
      final dias = [
        const Lancamento(data: '2026-12-27', bruto: 200, bonus: 80, km: 100),
      ];
      final corridas = [
        corrida('fechada', valor: 150, data: '2026-12-27'),
        corrida('rascunho', valor: 50, data: '2026-12-27'),
        corrida(
          'pendente-valor',
          valor: 80,
          origem: 'Particular',
          data: '2026-12-27',
        ),
        // Reajuste já estava fora na regra antiga: não tira.
        corrida('fechada', valor: 30, reajuste: true, data: '2026-12-27'),
      ];
      final ajustados = ajustarLancamentosRegraConfirmadoV75(dias, corridas);
      expect(ajustados.single.bruto, 150);
      expect(ajustados.single.bonus, 0);
      expect(ajustados.single.km, 100); // km manual/automático não mexe
    });

    test('consolidação: rascunho não entra, fechada entra uma vez', () {
      final rascunho = corrida('rascunho');
      final aposRascunho = calcularLancamentoAposCorridaAutomatica(
        atual: null,
        anterior: null,
        nova: rascunho,
        kmAutomaticoAntes: 0,
        kmAutomaticoDepois: 0,
      );
      expect(aposRascunho.bruto, 0);
      final fechada = corrida('fechada');
      final aposFechada = calcularLancamentoAposCorridaAutomatica(
        atual: aposRascunho,
        anterior: rascunho,
        nova: fechada,
        kmAutomaticoAntes: 0,
        kmAutomaticoDepois: 10,
      );
      expect(aposFechada.bruto, 50);
      expect(aposFechada.km, 10);
    });
  });

  group('janelas ancoradas em hoje', () {
    const config = ConfigMotorista(); // vencimento segunda

    test('diário é hoje, não o histórico', () {
      final dias = [
        const Lancamento(data: '2026-12-27', bruto: 500, km: 100),
        const Lancamento(data: '2026-12-28', bruto: 120, km: 40),
      ];
      final janela = janelaRelatorio(
        PeriodoRelatorio.diario,
        config,
        '2026-12-28',
      );
      expect(janela.titulo, contains('Hoje'));
      expect(kpisDaJanela(dias, janela).faturamento, 120);
      final ontem = janelaRelatorio(
        PeriodoRelatorio.diario,
        config,
        '2026-12-28',
        deslocamento: -1,
      );
      expect(kpisDaJanela(dias, ontem).faturamento, 500);
    });

    test('semanal é o ciclo 6+1 (ter–dom, pagamento seg)', () {
      // 28/12/2026 é segunda: pagamento hoje, ciclo 22–27.
      final janela = janelaRelatorio(
        PeriodoRelatorio.semanal,
        config,
        '2026-12-28',
      );
      expect(janela.inicio, DateTime(2026, 12, 22));
      expect(janela.ultimoDia, DateTime(2026, 12, 27));
      expect(janela.pagamento, DateTime(2026, 12, 28));
      expect(janela.titulo, contains('pagamento seg 28/12'));
      expect(janela.estado, contains('Pagamento hoje'));
      // Dia do pagamento fora da apuração do ciclo.
      final dias = [
        const Lancamento(data: '2026-12-27', bruto: 300, km: 100),
        const Lancamento(data: '2026-12-28', bruto: 999, km: 100),
      ];
      expect(kpisDaJanela(dias, janela).faturamento, 300);
      // Anterior: ciclo 15–20, pagamento 21.
      final anterior = janelaRelatorio(
        PeriodoRelatorio.semanal,
        config,
        '2026-12-28',
        deslocamento: -1,
      );
      expect(anterior.inicio, DateTime(2026, 12, 15));
      expect(anterior.pagamento, DateTime(2026, 12, 21));
    });

    test('semanal respeita diaVencimento configurado', () {
      const configSexta = ConfigMotorista(diaVencimentoSemana: DateTime.friday);
      // 28/12/2026 segunda; próximo vencimento sexta 01/01/27,
      // trabalho sáb 26/12–qui 31/12.
      final janela = janelaRelatorio(
        PeriodoRelatorio.semanal,
        configSexta,
        '2026-12-28',
      );
      expect(janela.pagamento, DateTime(2027, 1, 1));
      expect(janela.inicio, DateTime(2026, 12, 26));
      expect(janela.estado, contains('dia 3 de 6'));
    });

    test('mensal/anual correntes, futuro fora, virada de ano', () {
      final dias = [
        const Lancamento(data: '2026-11-30', bruto: 700, km: 100),
        const Lancamento(data: '2026-12-01', bruto: 100, km: 50),
        const Lancamento(data: '2026-12-28', bruto: 200, km: 50),
        const Lancamento(data: '2027-01-10', bruto: 999, km: 50),
      ];
      final mensal = janelaRelatorio(
        PeriodoRelatorio.mensal,
        config,
        '2026-12-28',
      );
      expect(mensal.titulo, contains('Dezembro/2026'));
      expect(mensal.estado, contains('dia 28 de 31'));
      expect(kpisDaJanela(dias, mensal).faturamento, 300);
      final anual = janelaRelatorio(
        PeriodoRelatorio.anual,
        config,
        '2026-12-28',
      );
      expect(kpisDaJanela(dias, anual).faturamento, 1000);
      // 01/01/27: mensal e anual viram, dezembro sai.
      final jan = janelaRelatorio(
        PeriodoRelatorio.mensal,
        config,
        '2027-01-01',
      );
      expect(jan.titulo, contains('Janeiro/2027'));
      expect(kpisDaJanela(dias, jan).faturamento, 0);
      final bucketsAno = agruparNaJanela(dias, anual);
      expect(bucketsAno.length, 12);
      expect(bucketsAno[10].bruto, 700); // novembro
      expect(bucketsAno[11].bruto, 300); // dezembro sem futuro
    });

    test('histórico de 1 dia declarado e médias rotuladas', () {
      final dias = [
        const Lancamento(
          data: '2026-12-28',
          bruto: 300,
          km: 100,
          combustivel: 60,
        ),
      ];
      final janela = janelaRelatorio(
        PeriodoRelatorio.mensal,
        config,
        '2026-12-28',
      );
      final kpis = kpisDaJanela(dias, janela);
      expect(kpis.mediaLiquidoDiaTrabalhado, 240);
      expect(kpis.mediaLiquidoDiaCorrido, closeTo(240 / 28, 0.001));
      final aviso = resumirHistorico(dias, '2026-12-28').aviso(janela);
      expect(aviso, contains('Histórico desde 28/12/26 (1 dia)'));
    });

    test('cenário A da auditoria: KPI muda por aba', () {
      // seg 21, ter 22, qua 23/12; hoje qua 23.
      final dias = [
        const Lancamento(
          data: '2026-12-21',
          bruto: 300,
          km: 100,
          combustivel: 60,
        ),
        const Lancamento(
          data: '2026-12-22',
          bruto: 400,
          km: 100,
          combustivel: 60,
        ),
        const Lancamento(
          data: '2026-12-23',
          bruto: 200,
          km: 100,
          combustivel: 60,
        ),
      ];
      double fat(PeriodoRelatorio t) => kpisDaJanela(
        dias,
        janelaRelatorio(t, config, '2026-12-23'),
      ).faturamento;
      expect(fat(PeriodoRelatorio.diario), 200); // só hoje
      expect(fat(PeriodoRelatorio.semanal), 600); // ciclo ter 22–dom 27
      expect(fat(PeriodoRelatorio.mensal), 900);
      expect(fat(PeriodoRelatorio.anual), 900);
    });
  });

  group('comparação equivalente', () {
    const config = ConfigMotorista();
    test('mês até dia 28 × mês passado até dia 28, com datas', () {
      final dias = [
        const Lancamento(data: '2026-11-28', bruto: 100, km: 50),
        const Lancamento(data: '2026-11-29', bruto: 1000, km: 50),
        const Lancamento(data: '2026-12-28', bruto: 150, km: 50),
      ];
      final comp = compararJanelaEquivalente(
        dias,
        config,
        PeriodoRelatorio.mensal,
        '2026-12-28',
      );
      expect(comp.kpisAnterior.liquido, 100); // 29/11 fora do equivalente
      expect(comp.diferencaLiquido, 50);
      expect(comp.variacaoPct, 50);
      expect(comp.texto(brl), contains('01/11–28/11/2026'));
    });

    test('anterior negativo: diferença em R\$, sem % invertida', () {
      final dias = [
        const Lancamento(
          data: '2026-11-10',
          bruto: 0,
          km: 50,
          combustivel: 100,
        ),
        const Lancamento(
          data: '2026-12-10',
          bruto: 50,
          km: 50,
          combustivel: 100,
        ),
      ];
      final comp = compararJanelaEquivalente(
        dias,
        config,
        PeriodoRelatorio.mensal,
        '2026-12-28',
      );
      expect(comp.kpisAnterior.liquido, -100);
      expect(comp.diferencaLiquido, 50);
      expect(comp.variacaoPct, isNull);
      expect(ComparativoSemanal.variacao(50, -100), isNull);
      expect(ComparativoSemanal.variacao(150, 100), 50);
      expect(comp.texto(brl), contains('a mais'));
      expect(comp.texto(brl), isNot(contains('% a menos')));
    });

    test('equilíbrio sem futuro; sem-km é bruto real do ciclo', () {
      final eq = calcularPontoEquilibrioSemana(
        [
          const Lancamento(
            data: '2026-12-27',
            bruto: 300,
            km: 100,
            combustivel: 50,
          ),
          const Lancamento(data: '2026-12-26', bruto: 999), // sem km
          const Lancamento(
            data: '2026-12-28',
            bruto: 777,
            km: 10,
          ), // pagamento/futuro p/ 27
        ],
        config,
        '2026-12-27',
      );
      expect(eq.brutoSemana, 1299);
    });
  });

  group('reconciliação e histórico', () {
    test('divergência lançamento × corrida confirmada avisa', () {
      const config = ConfigMotorista();
      final janela = janelaRelatorio(
        PeriodoRelatorio.diario,
        config,
        '2026-12-28',
      );
      final r = reconciliarFontes(
        [const Lancamento(data: '2026-12-28', bruto: 200, km: 80)],
        [corrida('fechada', valor: 50), corrida('rascunho', valor: 40)],
        janela,
      );
      expect(r.totalCorridasConfirmadas, 50);
      expect(r.pendentes, 1);
      expect(r.valorPendente, 40);
      expect(r.diverge, isTrue);
      // Só manual, sem corrida: sem alarme falso.
      final manual = reconciliarFontes(
        [const Lancamento(data: '2026-12-28', bruto: 200, km: 80)],
        const [],
        janela,
      );
      expect(manual.diverge, isFalse);
    });

    test('data inválida não quebra e futuro é contado', () {
      final h = resumirHistorico([
        const Lancamento(data: '2026-02-31', bruto: 1),
        const Lancamento(data: 'lixo', bruto: 1),
        const Lancamento(data: '2027-01-05', bruto: 1),
        const Lancamento(data: '2026-12-20', bruto: 1, km: 10),
      ], '2026-12-28');
      expect(h.lancamentosFuturos, 1);
      expect(h.diasDesdeUltimo, 8);
      expect(parseDataIso('2026-02-31'), isNull);
    });
  });

  group('CSV v75', () {
    test('padrão ;, CRLF, filtro por estado, colunas de reconciliação', () {
      final csv = gerarCsvCorridas([
        corrida('fechada', valor: 0), // confirmada zero entra no filtro
        corrida('rascunho', valor: 50),
        corrida('pendente-valor', valor: 60),
        corrida('em-andamento', valor: 70),
      ], somenteConfirmadas: true);
      final linhas = csv.split('\r\n');
      expect(linhas.first, contains('id;data;hora'));
      expect(linhas.first, contains('km_confirmado'));
      expect(linhas.first, contains('tempo_usado_min'));
      expect(linhas.length, 3); // cabeçalho + 1 + vazio final
      expect(linhas[1], contains(';sim;0,00;0,00;'));
    });

    test('escape RFC4180 CR/LF/aspas e anti-fórmula', () {
      const c = Corrida(
        data: '2026-12-28',
        hora: '10:00',
        valor: 10,
        status: 'fechada',
        bairroEmbarque: 'A\rB\nC"D;E',
        bairroDestino: ' =SOMA(A1)',
      );
      final csv = gerarCsvCorridas([c]);
      expect(csv, contains('"A\rB\nC""D;E"'));
      expect(csv, contains("' =SOMA(A1)"));
      expect(csv.endsWith('\r\n'), isTrue);
    });

    test('km_total fecha com componentes arredondados', () {
      const c = Corrida(
        data: '2026-12-28',
        hora: '10:00',
        valor: 10,
        status: 'fechada',
        kmIda: 0.125,
        kmDestino: 0.125,
      );
      final linha = gerarCsvCorridas([c]).split('\r\n')[1];
      // 0,13 + 0,13 = 0,26 (não 0,25 do total cru)
      expect(linha, contains(';0,13;0,13;0,26;0,26;'));
    });
  });

  group('brl e gráficos', () {
    test('carry e não-finito', () {
      expect(brl(1.999), 'R\$ 2,00');
      expect(brl(999.999), 'R\$ 1.000,00');
      expect(brl(-0.001), 'R\$ 0,00');
      expect(brl(double.nan), 'R\$ 0,00');
      expect(brl(1234.56), 'R\$ 1.234,56');
    });

    test('pontos com lacuna declarada', () {
      final janela = janelaRelatorio(
        PeriodoRelatorio.semanal,
        const ConfigMotorista(),
        '2026-12-28',
      );
      final pontos = pontosGrafico(
        agruparNaJanela([
          const Lancamento(data: '2026-12-27', bruto: 100, km: 50),
        ], janela),
      );
      expect(pontos.length, 6);
      expect(pontos.where((p) => p.temDados).length, 1);
      expect(pontos.first.temDados, isFalse);
    });
  });

  group('mapa v75', () {
    test('rascunho/pendente fora; homônimo por UF; Jd. = Jardim', () {
      Corrida c(
        String id,
        String status,
        String bairro,
        String uf, {
        double valor = 30,
      }) => Corrida(
        id: id,
        data: '2026-12-27',
        hora: '10:00',
        valor: valor,
        origem: 'Uber',
        status: status,
        kmDestino: 10,
        bairroEmbarque: bairro,
        cidadeEmbarque: 'Campinas',
        ufEmbarque: uf,
      );
      final res = calcularMapaBairros([
        c('1', 'fechada', 'Jd. Amanda', 'SP'),
        c('2', 'fechada', 'Jardim Amanda', 'SP'),
        c('3', 'fechada', 'Jardim Amanda', 'RJ'),
        c('4', 'rascunho', 'Centro', 'SP', valor: 999),
        c('5', 'pendente-valor', 'Centro', 'SP', valor: 999),
        c('6', 'em-andamento', 'Centro', 'SP', valor: 999),
      ], papel: PapelBairro.todos);
      expect(res.totalCorridasConsideradas, 3);
      expect(res.bairros.length, 2); // SP funde Jd./Jardim, RJ separado
      final sp = res.bairros.firstWhere((b) => b.uf == 'SP');
      expect(sp.totalChamadas, 2);
      expect(sp.geral.chamadasComKm, 2);
    });

    test('tempo real com segundos, tempoMin é estimado', () {
      final inicio = DateTime(2026, 12, 27, 10).millisecondsSinceEpoch;
      final c = Corrida(
        data: '2026-12-27',
        hora: '10:00',
        valor: 20,
        status: 'fechada',
        inicioMs: inicio,
        fimMs: inicio + 119000, // 1min59
      );
      expect(c.tempoUsado.min, closeTo(119 / 60, 0.001));
      expect(c.tempoUsado.origem, 'medido');
      const registrada = Corrida(
        data: '2026-12-27',
        hora: '10:00',
        valor: 20,
        status: 'fechada',
        tempoMin: 25,
      );
      expect(registrada.tempoUsado.estimado, isTrue);
    });
  });
}
