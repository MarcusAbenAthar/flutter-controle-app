import 'package:controle/services/outbox_nuvem.dart';
import 'package:flutter_test/flutter_test.dart';

OperacaoOutbox op(String id, {String uid = 'a'}) => OperacaoOutbox(
  id: id,
  uid: uid,
  colecao: 'corridas',
  documento: id,
  dados: {'valor': 10},
);

void main() {
  group('outbox durável', () {
    test('mesmo id não duplica', () {
      final o = OutboxNuvem([])..enfileirar(op('1'))..enfileirar(op('1'));
      expect(o.operacoes.length, 1);
    });

    test('operação de outra conta não sobe', () {
      final o = OutboxNuvem([op('1'), op('2', uid: 'b')]);
      expect(o.pendentesDe('a').map((e) => e.id), ['1']);
    });

    test('sincronizado sai da caixa; falha conta tentativa', () {
      final o = OutboxNuvem([op('1'), op('2')]);
      o.marcar('1', EstadoOutbox.sincronizado);
      o.marcar('2', EstadoOutbox.falhou);
      expect(o.operacoes.single.tentativas, 1);
      expect(o.pendentesDe('a').single.id, '2');
    });

    test('queda no meio: enviando volta a pendente', () {
      final o = OutboxNuvem([op('1')]);
      o.marcar('1', EstadoOutbox.enviando);
      o.recuperarAposQueda();
      expect(o.pendentesDe('a').length, 1);
    });

    test('serializa e volta igual; lixo não trava', () {
      final o = OutboxNuvem([op('1')]);
      expect(OutboxNuvem.desserializar(o.serializar()).operacoes.length, 1);
      expect(OutboxNuvem.desserializar('lixo').operacoes, isEmpty);
    });

    test('retry cresce com teto', () {
      expect(OutboxNuvem.esperaRetry(0).inSeconds, 5);
      expect(OutboxNuvem.esperaRetry(99).inSeconds, 300);
    });
  });
}
