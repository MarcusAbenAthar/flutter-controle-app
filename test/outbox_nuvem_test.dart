import 'package:controle/services/outbox_nuvem.dart';
import 'package:flutter_test/flutter_test.dart';

OperacaoOutbox op(
  String id, {
  String uid = 'a',
  String colecao = 'corridas',
  String? documento,
  Map<String, dynamic> dados = const {'valor': 10},
  bool excluir = false,
  EstadoOutbox estado = EstadoOutbox.pendente,
}) => OperacaoOutbox(
  id: id,
  uid: uid,
  colecao: colecao,
  documento: documento ?? id,
  dados: dados,
  excluir: excluir,
  estado: estado,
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
      final o = OutboxNuvem([op('1', excluir: true)]);
      final volta = OutboxNuvem.desserializar(o.serializar());
      expect(volta.operacoes.single.excluir, isTrue);
      expect(OutboxNuvem.desserializar('lixo').operacoes, isEmpty);
      expect(OutboxNuvem.desserializar(null).operacoes, isEmpty);
    });

    test('backoff ignora pendências ainda não tentadas', () {
      final falha = op('1').copiar(
        estado: EstadoOutbox.falhou,
        tentativas: 3,
      );
      final nova = op('2');
      expect(
        OutboxNuvem.tentativasParaRetry([falha, nova]),
        3,
      );
      expect(
        OutboxNuvem.tentativasParaRetry([nova]),
        1,
      );
    });

    test('retry dobra a espera e limita o teto em cinco minutos', () {
      expect(OutboxNuvem.esperaRetry(0).inSeconds, 5);
      expect(OutboxNuvem.esperaRetry(1).inSeconds, 10);
      expect(OutboxNuvem.esperaRetry(2).inSeconds, 20);
      expect(OutboxNuvem.esperaRetry(3).inSeconds, 40);
      expect(OutboxNuvem.esperaRetry(4).inSeconds, 80);
      expect(OutboxNuvem.esperaRetry(5).inSeconds, 160);
      expect(OutboxNuvem.esperaRetry(6).inSeconds, 300);
      expect(OutboxNuvem.esperaRetry(99).inSeconds, 300);
    });
  });

  group('estado visível da sincronização (A3)', () {
    test('conta só as operações da conta ativa e mostra falhas', () {
      final estado = EstadoSincronizacaoOutbox.calcular(
        operacoes: [
          op('1', estado: EstadoOutbox.falhou),
          op('2', estado: EstadoOutbox.enviando),
          op('3', uid: 'outra-conta'),
        ],
        uid: 'a',
        esperaRetry: const Duration(seconds: 10),
        motivoFalha: 'sem conexão com a nuvem',
      );

      expect(estado.pendentes, 2);
      expect(estado.falhas, 1);
      expect(estado.requerAtencao, isTrue);
      expect(estado.mensagem, contains('sem conexão com a nuvem'));
      expect(estado.mensagem, contains('Nova tentativa automática'));
    });

    test('expõe falha ao persistir e bloqueio de propriedade', () {
      final falhaLocal = EstadoSincronizacaoOutbox.calcular(
        operacoes: [op('1')],
        uid: 'a',
        falhaPersistencia: true,
      );
      expect(falhaLocal.requerAtencao, isTrue);
      expect(falhaLocal.mensagem, contains('guardar a fila'));

      final bloqueada = EstadoSincronizacaoOutbox.calcular(
        operacoes: [op('1')],
        uid: 'a',
        bloqueada: true,
      );
      expect(bloqueada.mensagem, contains('Nada é enviado para outra conta'));
    });

    test('sem UID informa uso local sem revelar pendências de outra conta', () {
      final estado = EstadoSincronizacaoOutbox.calcular(
        operacoes: [op('1', uid: 'conta-anterior')],
        uid: null,
      );
      expect(estado.semConta, isTrue);
      expect(estado.pendentes, 0);
      expect(estado.mensagem, contains('neste aparelho'));
    });
  });

  group('compactação por documento (A-03 fiação)', () {
    test('edição nova aposenta pendente do mesmo documento', () {
      final o = OutboxNuvem([])
        ..enfileirar(op('1', documento: 'dia', dados: {'bruto': 10}))
        ..enfileirar(op('2', documento: 'dia', dados: {'bruto': 20}));
      expect(o.operacoes.single.id, '2');
      expect(o.operacoes.single.dados['bruto'], 20);
    });

    test('exclusão aposenta set pendente e vice-versa', () {
      final o = OutboxNuvem([])
        ..enfileirar(op('1', documento: 'dia'))
        ..enfileirar(op('2', documento: 'dia', excluir: true));
      expect(o.operacoes.single.excluir, isTrue);
      o.enfileirar(op('3', documento: 'dia'));
      expect(o.operacoes.single.id, '3');
      expect(o.operacoes.single.excluir, isFalse);
    });

    test('mesmo documento de outra conta não é compactado', () {
      final o = OutboxNuvem([])
        ..enfileirar(op('1', documento: 'dia'))
        ..enfileirar(op('2', uid: 'b', documento: 'dia'));
      expect(o.operacoes.length, 2);
    });

    test('enviando fica e a nova entra atrás, na ordem', () {
      final o = OutboxNuvem([]);
      o.enfileirar(op('1', documento: 'dia', dados: {'bruto': 10}));
      o.marcar('1', EstadoOutbox.enviando);
      o.enfileirar(op('2', documento: 'dia', dados: {'bruto': 20}));
      expect(o.operacoes.map((e) => e.id), ['1', '2']);
      // Enviando confirma: sai só ela, a nova continua devendo.
      o.marcarSincronizado(o.operacoes.first);
      expect(o.pendentesDe('a').single.id, '2');
    });
  });

  group('marcarSincronizado', () {
    test('aposenta versão antiga falhada do mesmo documento', () {
      final o = OutboxNuvem([]);
      o.enfileirar(op('1', documento: 'dia', dados: {'bruto': 10}));
      o.marcar('1', EstadoOutbox.enviando);
      o.enfileirar(op('2', documento: 'dia', dados: {'bruto': 20}));
      o.marcar('1', EstadoOutbox.falhou);
      // A nova sobe e confirma: a antiga não pode voltar no
      // retry e sobrescrever o bruto novo com o velho.
      o.marcarSincronizado(o.operacoes.last);
      expect(o.operacoes, isEmpty);
    });

    test('não remove operação mais nova nem de outro documento', () {
      final o = OutboxNuvem([
        op('1', documento: 'dia'),
        op('2', documento: 'outro'),
        op('3', documento: 'dia'),
      ]);
      o.marcarSincronizado(o.operacoes.first);
      expect(o.operacoes.map((e) => e.id), ['2', '3']);
    });

    test('operação expurgada durante envio não apaga dado novo', () {
      final o = OutboxNuvem([]);
      final enviada = op('1', documento: 'dia');
      o.enfileirar(enviada);
      o.marcar('1', EstadoOutbox.enviando);
      // Limpar dados expurga; escrita nova entra depois.
      o.removerOnde((e) => e.uid == 'a');
      o.enfileirar(op('2', documento: 'dia'));
      o.marcarSincronizado(enviada);
      expect(o.operacoes.single.id, '2');
    });
  });

  group('expurgo e reconciliação', () {
    test('removerOnde expurga só o critério e conta', () {
      final o = OutboxNuvem([op('1'), op('2', uid: 'b'), op('3')]);
      expect(o.removerOnde((e) => e.uid == 'a'), 2);
      expect(o.operacoes.single.uid, 'b');
    });

    test('substituirPayloads troca payload e vira exclusão', () {
      final o = OutboxNuvem([
        op('1', colecao: 'lancamentos', documento: '2026-12-28',
            dados: {'bruto': 100}),
        op('2', colecao: 'lancamentos', documento: '2026-12-27',
            dados: {'bruto': 50}),
        op('3', colecao: 'lancamentos', documento: '2026-12-26',
            excluir: true),
        op('4', documento: 'corrida-1'),
      ]);
      o.substituirPayloads('a', 'lancamentos', {
        '2026-12-28': {'bruto': 80},
        '2026-12-27': null,
        '2026-12-26': {'bruto': 999},
      });
      final porId = {for (final e in o.operacoes) e.id: e};
      expect(porId['1']!.dados['bruto'], 80);
      expect(porId['2']!.excluir, isTrue);
      expect(porId['2']!.dados, isEmpty);
      // Exclusão pendente e outra coleção não são tocadas.
      expect(porId['3']!.excluir, isTrue);
      expect(porId['4']!.dados['valor'], 10);
    });

    test('substituirPayloads preserva estado e tentativas', () {
      final o = OutboxNuvem([
        op('1', colecao: 'lancamentos', documento: 'dia'),
      ]);
      o.marcar('1', EstadoOutbox.falhou);
      o.substituirPayloads('a', 'lancamentos', {
        'dia': {'bruto': 1},
      });
      expect(o.operacoes.single.estado, EstadoOutbox.falhou);
      expect(o.operacoes.single.tentativas, 1);
    });
  });
}
