import 'package:controle/models/lancamento.dart';
import 'package:controle/services/relatorios.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('meta do dia', () {
    test('progresso, falta e percentual', () {
      final p = calcularProgressoMeta(600, 450);
      expect(p.falta, 150);
      expect(p.percentual, 75);
      expect(p.fracao, 0.75);
      expect(p.batida, isFalse);
    });
    test('meta batida não falta nada e fração trava em 1', () {
      final p = calcularProgressoMeta(600, 720);
      expect(p.falta, 0);
      expect(p.percentual, 120);
      expect(p.fracao, 1);
      expect(p.batida, isTrue);
    });
    test('meta zero não divide por zero', () {
      final p = calcularProgressoMeta(0, 100);
      expect(p.percentual, 0);
      expect(p.fracao, 0);
    });
  });

  group('comparativo semanal', () {
    // 2026-12-21 é segunda; semana atual começa nela,
    // anterior é 14/12 (seg) a 20/12 (dom).
    final dias = [
      const Lancamento(data: '2026-12-21', bruto: 300, km: 100, combustivel: 50),
      const Lancamento(data: '2026-12-20', bruto: 700, km: 300, combustivel: 100),
      const Lancamento(data: '2026-12-14', bruto: 500, km: 200, combustivel: 100),
      const Lancamento(data: '2026-12-13', bruto: 999, km: 999, combustivel: 1),
    ];
    test('separa semana atual da anterior', () {
      final c = calcularComparativoSemanal(dias, '2026-12-21');
      expect(c.atual.liquido, 250);
      expect(c.atual.km, 100);
      expect(c.anterior.liquido, 1000);
      expect(c.anterior.km, 500);
      expect(c.anterior.custoKm, 0.4);
    });
    test('variação percentual com sinal', () {
      final c = calcularComparativoSemanal(dias, '2026-12-21');
      expect(c.variacaoLiquido, -75);
      expect(c.variacaoKm, -80);
      expect(c.variacaoCustoKm, closeTo(25, 0.001));
    });
    test('sem semana anterior, variação é null', () {
      final c = calcularComparativoSemanal(
          [const Lancamento(data: '2026-12-21', bruto: 300, km: 100)],
          '2026-12-21');
      expect(c.variacaoLiquido, isNull);
    });
  });

  group('ponto de equilíbrio da semana', () {
    test('ciclo 6+1: segunda é pagamento e não entra na apuração', () {
      // 21/12/2026 segunda (vencimento padrão); trabalho ter 15–dom 20.
      final eq = calcularPontoEquilibrioSemana(
        [
          const Lancamento(
              data: '2026-12-21', bruto: 500, km: 200, combustivel: 80),
          const Lancamento(
              data: '2026-12-20', bruto: 900, km: 300, combustivel: 100),
        ],
        const ConfigMotorista(custoCarroSemana: 935),
        '2026-12-21',
      );
      expect(eq.brutoSemana, 900);
      expect(eq.alvo, 1035);
      expect(eq.falta, 135);
      expect(eq.diasRestantes, 0);
      expect(eq.atingido, isFalse);
    });
  });

  group('melhor dia da semana', () {
    test('maior R\$/km dos apps médio ponderado, sem bônus', () {
      // 19/12/2026 sábado, 21/12 segunda. O bônus de segunda entra
      // no líquido, mas não pode inflar o R$/km nem virar o melhor dia.
      final melhor = melhorDiaSemana([
        const Lancamento(data: '2026-12-19', bruto: 600, km: 200, combustivel: 100),
        const Lancamento(
            data: '2026-12-21', bruto: 300, bonus: 400, km: 200, combustivel: 100),
      ]);
      expect(melhor?.diaSemana, DateTime.saturday);
      expect(melhor?.appsKm, 3.0);
    });
    test('sem km, sem melhor dia', () {
      expect(melhorDiaSemana(const []), isNull);
    });
  });
}
