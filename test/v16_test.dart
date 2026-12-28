import 'package:controle/models/lancamento.dart';
import 'package:controle/services/relatorios.dart';
import 'package:controle/services/textos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ponto de equilíbrio 6+1 (vencimento segunda, padrão)', () {
    // Dez/2026: 15 ter, 20 dom, 21 seg (pagamento), 22 ter (dia 1).
    const config = ConfigMotorista(custoCarroSemana: 935);
    final dias = [
      const Lancamento(data: '2026-12-14', bruto: 999, combustivel: 99),
      const Lancamento(data: '2026-12-15', bruto: 200, combustivel: 40),
      const Lancamento(data: '2026-12-20', bruto: 300, bonus: 50, combustivel: 60),
      const Lancamento(data: '2026-12-21', bruto: 777, combustivel: 77),
    ];

    test('no domingo, ciclo é terça–domingo e pagamento é amanhã', () {
      final eq = calcularPontoEquilibrioSemana(dias, config, '2026-12-20');
      expect(eq.vencimento, DateTime(2026, 12, 21));
      expect(eq.inicioCiclo, DateTime(2026, 12, 15));
      expect(eq.fimTrabalho, DateTime(2026, 12, 20));
      expect(eq.diasRestantes, 1);
      expect(eq.brutoSemana, 550); // 200 + 300 + 50 bônus
      expect(eq.combustivelSemana, 100);
      expect(eq.alvo, 1035);
      expect(eq.falta, 485);
    });

    test('na segunda (pagamento), o dia não entra e vence hoje', () {
      final eq = calcularPontoEquilibrioSemana(dias, config, '2026-12-21');
      expect(eq.diasRestantes, 0);
      expect(eq.vencimento, DateTime(2026, 12, 21));
      // Lançamento da própria segunda (777) fora; ciclo fechado ter–dom.
      expect(eq.brutoSemana, 550);
    });

    test('na terça (dia 1), vira o ciclo: novo vencimento na próxima segunda', () {
      final eq = calcularPontoEquilibrioSemana(
        [
          ...dias,
          const Lancamento(data: '2026-12-22', bruto: 150, combustivel: 30),
        ],
        config,
        '2026-12-22',
      );
      expect(eq.inicioCiclo, DateTime(2026, 12, 22));
      expect(eq.vencimento, DateTime(2026, 12, 28));
      expect(eq.diasRestantes, 6);
      expect(eq.brutoSemana, 150);
      expect(eq.combustivelSemana, 30);
    });

    test('vencimento definível: quarta como dia de pagamento', () {
      const cfg = ConfigMotorista(
          custoCarroSemana: 500, diaVencimentoSemana: DateTime.wednesday);
      // 24/12/2026 é quinta (dia 1), 30/12 quarta (pagamento).
      final eq = calcularPontoEquilibrioSemana(
        [
          const Lancamento(data: '2026-12-23', bruto: 999, combustivel: 9),
          const Lancamento(data: '2026-12-24', bruto: 100, combustivel: 10),
          const Lancamento(data: '2026-12-30', bruto: 888, combustivel: 8),
        ],
        cfg,
        '2026-12-24',
      );
      expect(eq.inicioCiclo, DateTime(2026, 12, 24));
      expect(eq.vencimento, DateTime(2026, 12, 30));
      expect(eq.diasRestantes, 6);
      expect(eq.brutoSemana, 100);
    });

    test('config antiga sem o campo cai no padrão segunda', () {
      final c = ConfigMotorista.fromJson(const {'custoCarroSemana': 900});
      expect(c.diaVencimentoSemana, DateTime.monday);
      final invalida =
          ConfigMotorista.fromJson(const {'diaVencimentoSemana': 99});
      expect(invalida.diaVencimentoSemana, DateTime.monday);
      final roundTrip = ConfigMotorista.fromJson(
          const ConfigMotorista(diaVencimentoSemana: DateTime.friday)
              .toJson());
      expect(roundTrip.diaVencimentoSemana, DateTime.friday);
    });
  });

  group('textos configuráveis do Firebase', () {
    test('sem documento: padrões embutidos', () {
      expect(TextosApp.mesclar(null).texto('nav.lancamentos'), 'Lançamentos');
      expect(TextosApp.mesclar(const {}).texto('conta.backup'), 'Backup');
    });

    test('documento parcial mistura remoto com padrão', () {
      final t = TextosApp.mesclar(const {
        'lancamentos.ganhos': 'Entradas',
        'chave.inventada': 'ignora',
        'conta.backup': '   ',
        'nav.dirigindo': 42,
      });
      expect(t.texto('lancamentos.ganhos'), 'Entradas');
      expect(t.texto('lancamentos.despesas'), 'Despesas');
      expect(t.texto('conta.backup'), 'Backup');
      expect(t.texto('nav.dirigindo'), 'Dirigindo');
      expect(t.diferencas, {'lancamentos.ganhos': 'Entradas'});
    });

    test('cache: diferencas volta ao mesmo resultado', () {
      final t = TextosApp.mesclar(const {'app.nome': 'Meu Controle'});
      final doCache = TextosApp.mesclar(t.diferencas);
      expect(doCache.texto('app.nome'), 'Meu Controle');
      expect(doCache.texto('app.kicker'), 'CONTROLE FINANCEIRO');
    });
  });
}
