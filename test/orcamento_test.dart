import 'package:controle/models/lancamento.dart';
import 'package:controle/services/orcamento.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('orçamento Campinas-Jundiaí 48km', () {
    final r = calcularOrcamento(
      km: 48,
      minutos: 50,
      pedagios: 28.60,
      adicional: 0,
      config: const ConfigMotorista(),
    );
    // 48*(0,6233+0,37) + 50*0,50 + 28,60 = 101,28
    expect(r.preco, closeTo(101.28, 0.05));
    expect(r.precoKm, closeTo(2.11, 0.02));
  });

  test('orçamento Campinas-Hortolândia 30km/60min (caso do print)', () {
    // Config do Marcus: 935/semana, 1500 km/semana, 10 km/l,
    // R$ 3,70, R$ 0,50/min. Antes do conserto do parse dava R$ 4.981,00.
    final config = ConfigMotorista(
      custoCarroSemana: parseNum('935.00'),
      kmSemana: parseNum('1500'),
      consumoKmL: parseNum('10.0'),
      precoCombustivel: parseNum('3.70'),
      valorMinuto: parseNum('0.50'),
    );
    expect(config.custoCarroKm, closeTo(0.62, 0.01));
    expect(config.custoCombustivelKm, closeTo(0.37, 0.001));
    final r = calcularOrcamento(
      km: parseNum('30'),
      minutos: parseNum('60'),
      pedagios: parseNum('0'),
      adicional: parseNum('0'),
      config: config,
    );
    // 30*(0,6233+0,37) + 60*0,50 = 59,80
    expect(r.preco, closeTo(59.80, 0.01));
    expect(r.precoKm, closeTo(1.99, 0.01));
    expect(r.custoTempo, closeTo(30, 0.001));
    expect(brl(r.preco), 'R\$ 59,80');
  });

  test('parseNum pt-BR aceita vírgula, ponto e milhar', () {
    expect(parseNum('935'), 935);
    expect(parseNum('935,00'), 935);
    expect(parseNum('935.00'), 935);
    expect(parseNum('0,50'), 0.50);
    expect(parseNum('0.50'), 0.50);
    expect(parseNum('3,70'), 3.70);
    expect(parseNum('3.70'), 3.70);
    expect(parseNum('10.0'), 10);
    expect(parseNum('1.500'), 1500);
    expect(parseNum('1.500,00'), 1500);
    expect(parseNum('1,500.00'), 1500);
    expect(parseNum('R\$ 14,30'), 14.30);
    expect(parseNum(''), 0);
    expect(parseNum('abc'), 0);
  });

  test('brl formata com milhar e vírgula', () {
    expect(brl(0), 'R\$ 0,00');
    expect(brl(59.8), 'R\$ 59,80');
    expect(brl(1234.56), 'R\$ 1.234,56');
    expect(brl(4981), 'R\$ 4.981,00');
  });

  test('lançamento líquido e R\$/km só dos apps', () {
    const l = Lancamento(
        data: '2026-12-19', bruto: 300, km: 150, combustivel: 60, alimentacao: 30);
    expect(l.liquido, 210);
    expect(l.appsKm, 2.0);
  });

  test('particular/bônus entra no líquido, mas fora do R\$/km', () {
    // Dia real 21/12/2026: apps 439,30 + particular 100 em 254,2 km,
    // combustível 88,32. Líquido 450,98; R$/km 1,73 (só apps).
    const l = Lancamento(
        data: '2026-12-21',
        bruto: 439.30,
        bonus: 100,
        km: 254.2,
        combustivel: 88.32);
    expect(l.liquido, closeTo(450.98, 0.001));
    expect(l.appsKm, closeTo(1.73, 0.01));
  });
}
