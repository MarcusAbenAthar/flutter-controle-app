import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/relatorios.dart';
import 'package:controle/services/voz_parser.dart';

void main() {
  group('v77 validação destrava caso normal (print 28/12 09:07)', () {
    Corrida presa({
      required double valor,
      required int inicioMin,
      required int duracaoMin,
      int estimado = 20,
      int ida = 5,
    }) {
      final inicio = DateTime(2026, 12, 28, 8, inicioMin);
      return Corrida(
        id: 'c$inicioMin',
        data: '2026-12-28',
        hora: '08:$inicioMin',
        valor: valor,
        origem: '99',
        automatica: true,
        status: 'fechada',
        kmIda: 0.3,
        kmDestino: 2.4,
        tempoEstimadoMin: estimado,
        tempoIdaMin: ida,
        valorDoCard: true,
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        inicioMs: inicio.millisecondsSinceEpoch,
        fimMs: inicio.add(Duration(minutes: duracaoMin)).millisecondsSinceEpoch,
      );
    }

    test('R\$ 8,10 e R\$ 15,00 compatíveis confirmam sem toque', () {
      final alteradas = destravarValidacaoCompativel([
        presa(valor: 8.10, inicioMin: 41, duracaoMin: 9, estimado: 7, ida: 2),
        presa(valor: 15.00, inicioMin: 14, duracaoMin: 25),
      ]);
      expect(alteradas, hasLength(2));
      for (final c in alteradas) {
        expect(c.reajusteAConfirmar, isFalse);
        expect(c.valorLidoDaTela, isFalse);
        expect(c.confirmado, isTrue);
      }
      expect(
        alteradas.fold(0.0, (s, c) => s + c.valorConfirmado),
        closeTo(23.10, 0.001),
      );
    });

    test('excesso provado continua reajuste fora do bruto', () {
      final alteradas = destravarValidacaoCompativel([
        presa(valor: 15.00, inicioMin: 14, duracaoMin: 60),
      ]);
      expect(alteradas, isEmpty);
    });

    test('sem estimado do card não destrava no escuro', () {
      final alteradas = destravarValidacaoCompativel([
        presa(valor: 15.00, inicioMin: 14, duracaoMin: 25, estimado: 0, ida: 0),
      ]);
      expect(alteradas, isEmpty);
    });

    test('cronômetro compatível fecha confirmado, sem conferir', () {
      final inicio = DateTime(2026, 12, 28, 8, 41);
      final rascunho = Corrida(
        id: 'cron',
        data: '2026-12-28',
        hora: '08:41',
        valor: 8.10,
        origem: '99',
        automatica: true,
        status: 'rascunho',
        kmDestino: 2.4,
        tempoEstimadoMin: 7,
        tempoIdaMin: 2,
        valorDoCard: true,
        valorLidoDaTela: true,
        inicioMs: inicio.millisecondsSinceEpoch,
        atualizadaMs: inicio
            .add(const Duration(minutes: 9))
            .millisecondsSinceEpoch,
      );
      final alteradas = expirarRascunhosPresos([
        rascunho,
      ], inicio.add(const Duration(minutes: 16)));
      final c = alteradas.single;
      expect(c.status, 'fechada');
      expect(c.reajusteAConfirmar, isFalse);
      expect(c.valorLidoDaTela, isFalse);
      expect(c.confirmado, isTrue);
    });
  });

  group('v77 ciclo no dia do pagamento', () {
    test('segunda 28/12: ciclo de trabalho termina domingo 27/12', () {
      // Vencimento segunda (weekday 1): janela terça→domingo,
      // hoje (pagamento) fora — a Conta rotula "Ciclo até
      // ontem" em vez de parecer soma menor que o dia.
      const config = ConfigMotorista(diaVencimentoSemana: 1);
      final (ini, fim, _) = janelaPeriodo(
        PeriodoConsulta.cicloAtual,
        config,
        '2026-12-28',
      );
      expect(ini, DateTime(2026, 12, 22));
      expect(fim, DateTime(2026, 12, 28));
    });
  });
}
