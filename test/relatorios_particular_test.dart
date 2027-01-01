import 'package:controle/models/lancamento.dart';
import 'package:controle/services/relatorios.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regressão 30/12: parcial real bruto R$ 100,60 em 84,9 km
/// (R$ 1,18/km) = 99 R$ 24,90 + particular R$ 75,70 sem
/// pedágio. Lançamentos mostrava R$ 0,29/km "apps"
/// (24,90 ÷ 84,9: km do particular no denominador) e
/// Relatórios, com snapshot velho, só os R$ 24,90/20 km,
/// margem 100% e custo zerado apesar do custo configurado.
void main() {
  const dia = Lancamento(
    data: '2026-12-30',
    bruto: 24.90, // apps (99)
    bonus: 75.70, // particular
    km: 84.9, // km do dia (apps + particular)
  );
  const corridas = [
    Corrida(
      data: '2026-12-30',
      hora: '08:00',
      valor: 24.90,
      origem: '99',
      kmDestino: 19.8,
    ),
    Corrida(
      data: '2026-12-30',
      hora: '09:00',
      valor: 75.70,
      origem: 'Particular',
      kmDestino: 65.1,
    ),
  ];
  const config = ConfigMotorista(
    custoCarroSemana: 935,
    kmSemana: 1500,
    consumoKmL: 10,
    precoCombustivel: 3.70,
  );

  test('relatório soma apps + particular + km do dia', () {
    final janela = janelaRelatorio(
      PeriodoRelatorio.diario,
      config,
      '2026-12-30',
    );
    final kpis = kpisDaJanela(
      [dia],
      janela,
      corridas: corridas,
      config: config,
    );

    expect(kpis.faturamento, closeTo(100.60, 0.001));
    expect(kpis.brutoApps, closeTo(24.90, 0.001));
    expect(kpis.brutoParticular, closeTo(75.70, 0.001));
    expect(kpis.km, closeTo(84.9, 0.001));
    // R$/km total do dia: 100,60 ÷ 84,9 = 1,18.
    expect(kpis.rsKmTotal, closeTo(100.60 / 84.9, 0.001));
    expect(kpis.rsKmTotal.toStringAsFixed(2), '1.18');
  });

  test('R\$/km apps sem o km do particular (não 0,29)', () {
    final janela = janelaRelatorio(
      PeriodoRelatorio.diario,
      config,
      '2026-12-30',
    );
    final dados = agruparNaJanela([dia], janela, corridas: corridas);
    final kpis = calcularKpis(dados, config: config);

    expect(kpis.kmParticular, closeTo(65.1, 0.001));
    expect(kpis.kmApps, closeTo(19.8, 0.001));
    // 24,90 ÷ 19,8 = 1,26 — nunca 24,90 ÷ 84,9 = 0,29.
    expect(kpis.eficiencia, closeTo(24.90 / 19.8, 0.001));
    expect(dados.single.appsKm, closeTo(24.90 / 19.8, 0.001));
    expect(dados.single.rsKmTotal, closeTo(100.60 / 84.9, 0.001));
    expect(appsKmDoDia(dia, corridas), closeTo(24.90 / 19.8, 0.001));
  });

  test('custo não zera com custo configurado; margem não é 100%', () {
    final janela = janelaRelatorio(
      PeriodoRelatorio.diario,
      config,
      '2026-12-30',
    );
    final kpis = kpisDaJanela(
      [dia],
      janela,
      corridas: corridas,
      config: config,
    );

    // Gasto lançado é zero, mas carro+combustível configurado
    // custa ~R$ 0,99/km: custo/km e margem refletem isso.
    expect(kpis.custoKm, closeTo(config.custoTotalKm, 0.001));
    expect(kpis.custoKm, greaterThan(0));
    expect(kpis.margem, lessThan(100));
    expect(
      kpis.margem,
      closeTo((100.60 - 84.9 * config.custoTotalKm) / 100.60 * 100, 0.01),
    );
    // Líquido lançado continua o do dia (sem gasto lançado):
    // custo configurado é piso da margem/custo, não lançamento.
    expect(kpis.liquido, closeTo(100.60, 0.001));
  });

  test('gasto lançado maior que o configurado manda (sem dupla contagem)', () {
    const diaGasto = Lancamento(
      data: '2026-12-30',
      bruto: 24.90,
      bonus: 75.70,
      km: 84.9,
      combustivel: 200,
    );
    final janela = janelaRelatorio(
      PeriodoRelatorio.diario,
      config,
      '2026-12-30',
    );
    final kpis = kpisDaJanela(
      [diaGasto],
      janela,
      corridas: corridas,
      config: config,
    );
    expect(kpis.custoKm, closeTo(200 / 84.9, 0.001));
    expect(kpis.margem, closeTo((100.60 - 200) / 100.60 * 100, 0.01));
  });

  test('particular não confirmado não separa km', () {
    const pendente = Corrida(
      data: '2026-12-30',
      hora: '09:00',
      valor: 75.70,
      origem: 'Particular',
      kmDestino: 65.1,
      reajusteAConfirmar: true,
    );
    expect(kmParticularDoDia(dia, [pendente]), 0);
    expect(kmAppsDoDia(dia, [pendente]), closeTo(84.9, 0.001));
  });

  test('dia legado sem particular: apps usa o km do dia', () {
    const legado = Lancamento(data: '2026-12-29', bruto: 100, km: 50);
    expect(appsKmDoDia(legado, const []), 2);
    final dados = agruparPorPeriodo([legado], PeriodoRelatorio.diario);
    expect(dados.single.appsKm, 2);
    expect(dados.single.rsKmTotal, 2);
  });

  test('melhor dia da semana separa o km do particular', () {
    final lista = rendimentoPorDiaSemana(
      [dia],
      hojeIso: '2026-12-30',
      corridas: corridas,
    );
    expect(lista.single.appsKm, closeTo(24.90 / 19.8, 0.001));
  });

  test('print 30/12 15:06: KM da Hoje é km em corrida, não do dia', () {
    const diaPrint = Lancamento(
      data: '2026-12-30',
      bruto: 185.98,
      bonus: 75.70,
      km: 85,
    );
    const corridasPrint = [
      Corrida(
        data: '2026-12-30',
        hora: '13:50',
        valor: 185.98,
        origem: '99',
        kmDestino: 115.5,
      ),
      Corrida(
        data: '2026-12-30',
        hora: '07:00',
        valor: 75.70,
        origem: 'Particular',
        kmDestino: 57,
      ),
    ];
    expect(
      kmCorridasConfirmadoDoDia('2026-12-30', corridasPrint),
      closeTo(172.5, 0.001),
    );
    expect(kmEfetivoDoDia(diaPrint, corridasPrint), closeTo(172.5, 0.001));
    expect(appsKmDoDia(diaPrint, corridasPrint).toStringAsFixed(2), '1.61');
    const diaOdometro = Lancamento(data: '2026-12-30', km: 196.4);
    expect(kmEfetivoDoDia(diaOdometro, corridasPrint), closeTo(196.4, 0.001));
  });
}
