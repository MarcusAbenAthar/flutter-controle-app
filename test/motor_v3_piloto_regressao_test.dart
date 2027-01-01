import 'package:flutter_test/flutter_test.dart';

import '../lib/models/lancamento.dart';
import '../lib/services/leitura_filas.dart';
import '../lib/services/motor_v3_invariantes.dart';

Corrida corrida({
  String id = '',
  String captureId = '',
  double valor = 25,
  double kmDestino = 10,
  String status = 'fechada',
  bool reajusteAConfirmar = false,
  bool valorLidoDaTela = false,
  double valorFinalVisto = 0,
  int inicioMs = 100000,
  int fimMs = 700000,
  int atualizadaMs = 700000,
  int tempoEstimadoMin = 10,
}) => Corrida(
  data: '2027-01-01',
  hora: '10:00',
  valor: valor,
  origem: 'Uber',
  id: id,
  automatica: true,
  status: status,
  kmDestino: kmDestino,
  inicioMs: inicioMs,
  fimMs: fimMs,
  atualizadaMs: atualizadaMs,
  tempoEstimadoMin: tempoEstimadoMin,
  reajusteAConfirmar: reajusteAConfirmar,
  valorLidoDaTela: valorLidoDaTela,
  valorFinalVisto: valorFinalVisto,
  captureId: captureId,
);

void main() {
  group('Motor V3 — regressões Piloto', () {
    test('duplicata exata com mesmo instante e km não escapa', () {
      final existente = corrida(id: 'a');
      final candidata = corrida(id: 'b');

      expect(
        suspeitaDuplicidadeMesmoValor(
          candidata: candidata,
          existentes: [existente],
        ),
        isTrue,
      );
    });

    test('destravar não apaga marca sem valor final provado', () {
      final c = corrida(
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        valorFinalVisto: 0,
      );

      expect(destravarValidacaoCompativel([c]), isEmpty);
    });

    test('destravar exige valor final igual e km positivo', () {
      final c = corrida(
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        valorFinalVisto: 25,
      );
      final destravada = destravarValidacaoCompativel([c]);

      expect(destravada, hasLength(1));
      expect(destravada.single.reajusteAConfirmar, isFalse);
      expect(destravada.single.valorLidoDaTela, isFalse);
    });

    test('destravar mantém conferência quando km é zero', () {
      final c = corrida(
        kmDestino: 0,
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        valorFinalVisto: 25,
      );

      expect(destravarValidacaoCompativel([c]), isEmpty);
    });

    test('cronômetro não confirma valor com km zero', () {
      const inicio = 100000;
      final c = corrida(
        kmDestino: 0,
        status: 'rascunho',
        reajusteAConfirmar: false,
        valorLidoDaTela: true,
        valorFinalVisto: 0,
        inicioMs: inicio,
        fimMs: 0,
        atualizadaMs: inicio + 20 * 60000,
        tempoEstimadoMin: 10,
      );

      final (alteradas, _) = expirarRascunhosPresosDetalhado(
        [c],
        DateTime.fromMillisecondsSinceEpoch(inicio + 30 * 60000),
      );

      expect(alteradas, hasLength(1));
      expect(alteradas.single.status, 'fechada');
      expect(alteradas.single.kmDestino, 0);
      expect(alteradas.single.reajusteAConfirmar, isTrue);
      expect(alteradas.single.confirmado, isFalse);
    });
  });
}
