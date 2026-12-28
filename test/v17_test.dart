import 'package:controle/models/lancamento.dart';
import 'package:controle/services/copiloto.dart';
import 'package:controle/services/textos.dart';
import 'package:controle/services/voz_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Dez/2026: 21 seg (pagamento), 22 ter (dia 1), 24 qui,
  // 27 dom (último dia de trabalho), 28 seg (pagamento).
  const config = ConfigMotorista(custoCarroSemana: 600);

  group('ritmo do pagamento no ciclo 6+1', () {
    test('dias parciais: projeta pelo ritmo dos dias trabalhados', () {
      final r = calcularRitmoPagamento(
        [
          const Lancamento(data: '2026-12-22', bruto: 300, combustivel: 60),
          const Lancamento(data: '2026-12-23', bruto: 300, combustivel: 60),
        ],
        config,
        '2026-12-24', // quinta, ainda sem lançamento hoje
      )!;
      expect(r.diasTrabalhados, 2);
      expect(r.diasRestantes, 3); // sex, sáb, dom; segunda é pagamento
      expect(r.ritmoLiquidoCombustivelDia, 240);
      // Bruto projetado 600 + 300×3 = 1500; alvo 600 + 120 + 60×3.
      expect(r.sobraProjetada, 600);
      expect(r.fechaNoRitmo, isTrue);
      expect(r.vencimento, DateTime(2026, 12, 28));
    });

    test('não fecha: falta projetada e bruto necessário por dia', () {
      const cfg = ConfigMotorista(custoCarroSemana: 2000);
      final r = calcularRitmoPagamento(
        [
          const Lancamento(data: '2026-12-22', bruto: 300, combustivel: 60),
          const Lancamento(data: '2026-12-23', bruto: 300, combustivel: 60),
        ],
        cfg,
        '2026-12-24',
      )!;
      expect(r.sobraProjetada, -800);
      expect(r.fechaNoRitmo, isFalse);
      expect(r.necessarioPorDiaRestante, closeTo(566.67, 0.01));
      final aviso = calcularCopiloto(
        [
          const Lancamento(data: '2026-12-22', bruto: 300, combustivel: 60),
          const Lancamento(data: '2026-12-23', bruto: 300, combustivel: 60),
        ],
        cfg,
        '2026-12-24',
      ).ritmoPagamento;
      // v30: 2 dias trabalhados = base fraca, sem projetar a
      // falta de fechamento como fato; falta atual conferível.
      expect(aviso.texto, contains('Base fraca para projetar'));
      expect(aviso.texto, contains('faltam R\$ 1.520,00'));
      expect(aviso.texto, contains('3 dias de trabalho'));
      expect(aviso.detalhe, contains('não é saldo em conta'));
    });

    test('folga no ciclo não entra no ritmo nem volta como restante', () {
      final r = calcularRitmoPagamento(
        [
          const Lancamento(data: '2026-12-22', bruto: 300, combustivel: 60),
          // 23/12 sem lançamento: folga.
          const Lancamento(data: '2026-12-24', bruto: 150, combustivel: 30),
        ],
        config,
        '2026-12-24',
      )!;
      expect(r.diasTrabalhados, 2);
      expect(r.diasRestantes, 3);
      expect(r.brutoAtual, 450);
    });

    test('particular entra no bruto do ciclo; futuro e pagamento fora', () {
      final r = calcularRitmoPagamento(
        [
          const Lancamento(
              data: '2026-12-22', bruto: 200, bonus: 100, combustivel: 60),
          const Lancamento(data: '2026-12-25', bruto: 9999, combustivel: 1),
          const Lancamento(data: '2026-12-28', bruto: 8888, combustivel: 1),
        ],
        config,
        '2026-12-24',
      )!;
      expect(r.diasTrabalhados, 1);
      expect(r.brutoAtual, 300); // 200 apps + 100 particular
    });

    test('dia do pagamento: ciclo fechado, sem projeção', () {
      final r = calcularRitmoPagamento(
        [
          const Lancamento(data: '2026-12-22', bruto: 400, combustivel: 50),
          const Lancamento(data: '2026-12-27', bruto: 400, combustivel: 50),
        ],
        config,
        '2026-12-28',
      )!;
      expect(r.diasRestantes, 0);
      expect(r.sobraProjetada, 100); // 800 − (600 + 100)
    });

    test('sem dia trabalhado no ciclo: sem aviso', () {
      expect(
          calcularRitmoPagamento(
              [const Lancamento(data: '2026-12-20', bruto: 500)],
              config,
              '2026-12-24'),
          isNull);
    });
  });

  group('R\$/km dos apps: ciclo atual × anterior', () {
    final dias = [
      // Ciclo anterior: ter 15 a dom 20; seg 21 é pagamento, fora.
      const Lancamento(data: '2026-12-15', bruto: 400, bonus: 500, km: 200),
      const Lancamento(data: '2026-12-20', bruto: 200, km: 100),
      const Lancamento(data: '2026-12-21', bruto: 999, km: 10),
      // Ciclo atual: ter 22 em diante.
      const Lancamento(data: '2026-12-22', bruto: 300, bonus: 900, km: 100),
      const Lancamento(data: '2026-12-23', bruto: 150, km: 100),
    ];

    test('particular fora do numerador nos dois ciclos', () {
      final r = calcularRsKmCiclo(dias, config, '2026-12-24')!;
      expect(r.anterior, 2.0); // 600 apps / 300 km
      expect(r.atual, 2.25); // 450 apps / 200 km
      expect(r.variacaoPercentual, closeTo(12.5, 0.001));
      final aviso = calcularCopiloto(dias, config, '2026-12-24').rsKmCiclo;
      expect(aviso.texto, contains('R\$ 2,25/km'));
      expect(aviso.texto, contains('13% acima'));
    });

    test('sem km no ciclo anterior: sem comparação inventada', () {
      expect(
          calcularRsKmCiclo(
              [const Lancamento(data: '2026-12-22', bruto: 300, km: 100)],
              config,
              '2026-12-24'),
          isNull);
    });
  });

  group('melhor e pior dia por líquido médio', () {
    test('amostra mínima de 2; dia único gigante não afirma nada', () {
      final dias = [
        // Sábados: líquido 400, 500, 600 → média 500.
        const Lancamento(data: '2026-12-05', bruto: 500, combustivel: 100, km: 200),
        const Lancamento(data: '2026-12-12', bruto: 600, combustivel: 100, km: 200),
        const Lancamento(data: '2026-12-19', bruto: 700, combustivel: 100, km: 200),
        // Terças: líquido 200, 300 → média 250.
        const Lancamento(data: '2026-12-01', bruto: 300, combustivel: 100, km: 200),
        const Lancamento(data: '2026-12-08', bruto: 400, combustivel: 100, km: 200),
        // Segunda única enorme: amostra 1, fora da afirmação.
        const Lancamento(data: '2026-12-21', bruto: 9999),
      ];
      final lista = liquidoMedioPorDiaSemana(dias);
      expect(lista.length, 2);
      expect(lista.first.diaSemana, DateTime.saturday);
      expect(lista.first.liquidoMedio, 500);
      expect(lista.first.ocorrencias, 3);
      expect(lista.last.diaSemana, DateTime.tuesday);
      expect(lista.last.liquidoMedio, 250);
      final aviso = calcularCopiloto(dias, config, '2026-12-24').diasSemana;
      expect(aviso.texto, contains('Melhor dia: sábado'));
      expect(aviso.texto, contains('Pior: terça'));
    });

    test('só um dia da semana com amostra: sem aviso', () {
      final dias = [
        const Lancamento(data: '2026-12-05', bruto: 500),
        const Lancamento(data: '2026-12-12', bruto: 600),
        const Lancamento(data: '2026-12-01', bruto: 300),
      ];
      expect(calcularCopiloto(dias, config, '2026-12-24').diasSemana.texto,
          isNull);
    });
  });

  group('histórico insuficiente e resumo falado', () {
    test('sem lançamentos: nenhum aviso, frase honesta', () {
      final c = calcularCopiloto(const [], config, '2026-12-24');
      expect(c.temAlgumDado, isFalse);
      expect(c.avisos.every((a) => a.texto == null), isTrue);
      expect(c.resumoFalado, contains('juntando seus dias'));
    });

    test('resumo falado junta só os avisos com dado', () {
      final c = calcularCopiloto(
        [const Lancamento(data: '2026-12-22', bruto: 300, combustivel: 60)],
        config,
        '2026-12-24',
      );
      expect(c.temAlgumDado, isTrue);
      expect(c.resumoFalado, contains('Base fraca para projetar'));
      expect(c.resumoFalado, isNot(contains('Melhor dia')));
    });
  });

  group('voz: comando do copiloto', () {
    test('variações naturais de "como tô?"', () {
      for (final frase in [
        'como tô?',
        'como eu tô',
        'como estou?',
        'qual meu ritmo?',
        'vai fechar a fatura?',
        'qual meu melhor dia?',
        'copiloto, como anda?',
      ]) {
        expect(interpretarComando(frase).tipo, TipoComandoVoz.copiloto,
            reason: frase);
      }
    });

    test('não rouba os comandos existentes', () {
      expect(interpretarComando('fechar o dia, km final 377').tipo,
          TipoComandoVoz.fecharDia);
      expect(interpretarComando('quanto eu fiz hoje?').tipo,
          TipoComandoVoz.resumoHoje);
      expect(interpretarComando('mais 43 e 18').tipo,
          TipoComandoVoz.lancarCorrida);
    });
  });

  group('rótulos do copiloto configuráveis', () {
    test('padrões embutidos e mistura remota', () {
      expect(TextosApp.padrao.texto('copiloto.titulo'), 'Copiloto');
      final t = TextosApp.mesclar(const {'copiloto.titulo': 'Meu copiloto'});
      expect(t.texto('copiloto.titulo'), 'Meu copiloto');
      expect(t.texto('copiloto.ritmo'), 'Ritmo do pagamento');
    });
  });
}
