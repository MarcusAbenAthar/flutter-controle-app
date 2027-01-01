import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/screens/tela_conta.dart';
import 'package:controle/services/atualizacao.dart';

/// v54: seção "Atualização do app" com UM bloco só. O print do
/// Marcus (25/12) mostrava "Instalar versão 1.47.0" duas vezes:
/// bloco manual da v48 + bloco antigo do automático renderizando
/// o mesmo estado. Agora o estado único decide texto e botão.
void main() {
  EstadoUnicoAtualizacao unico({
    EstadoBotaoAtualizacao manual = EstadoBotaoAtualizacao.inicial,
    String versaoNovaManual = '',
    int percentualManual = -1,
    EstadoAtualizacaoAutomatica automatica =
        const EstadoAtualizacaoAutomatica(),
    int codigoInstalado = 51,
  }) =>
      estadoUnicoAtualizacao(
        manual: manual,
        versaoNovaManual: versaoNovaManual,
        percentualManual: percentualManual,
        automatica: automatica,
        codigoInstalado: codigoInstalado,
      );

  group('estado único (v54)', () {
    test('pronta pela automática vira pronta sem verificar antes', () {
      final u = unico(
        automatica: const EstadoAtualizacaoAutomatica(
          prontaCodigo: 53,
          prontaNome: '1.47.0',
        ),
      );
      expect(u.estado, EstadoBotaoAtualizacao.pronta);
      expect(u.versaoNova, '1.47.0');
    });

    test('manual pronta + automática pronta = um estado só', () {
      // Cenário exato do print: os dois lados diziam "pronta".
      final u = unico(
        manual: EstadoBotaoAtualizacao.pronta,
        versaoNovaManual: '1.47.0',
        automatica: const EstadoAtualizacaoAutomatica(
          prontaCodigo: 53,
          prontaNome: '1.47.0',
        ),
      );
      expect(u.estado, EstadoBotaoAtualizacao.pronta);
      expect(u.versaoNova, '1.47.0');
    });

    test('baixando pela automática mostra percentual dela', () {
      final u = unico(
        automatica: const EstadoAtualizacaoAutomatica(
          baixandoCodigo: 54,
          baixandoNome: '1.48.0',
          baixandoPercentual: 42,
        ),
      );
      expect(u.estado, EstadoBotaoAtualizacao.baixando);
      expect(u.versaoNova, '1.48.0');
      expect(u.percentual, 42);
    });

    test('ação manual em andamento manda sobre o automático', () {
      final u = unico(
        manual: EstadoBotaoAtualizacao.verificando,
        automatica: const EstadoAtualizacaoAutomatica(
          prontaCodigo: 53,
          prontaNome: '1.47.0',
        ),
      );
      expect(u.estado, EstadoBotaoAtualizacao.verificando);
    });

    test('pronta antiga (já instalada) não ressuscita', () {
      final u = unico(
        automatica: const EstadoAtualizacaoAutomatica(
          prontaCodigo: 51,
          prontaNome: '1.45.0',
        ),
      );
      expect(u.estado, EstadoBotaoAtualizacao.inicial);
    });

    test('sem automático, vale o estado manual', () {
      for (final e in [
        EstadoBotaoAtualizacao.inicial,
        EstadoBotaoAtualizacao.atualizado,
        EstadoBotaoAtualizacao.disponivel,
        EstadoBotaoAtualizacao.erro,
      ]) {
        expect(unico(manual: e).estado, e);
      }
    });
  });

  group('bloco único na tela (v54)', () {
    Future<void> montar(
      WidgetTester tester, {
      required EstadoUnicoAtualizacao estado,
      bool ligada = true,
      String? textoFalha,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocoAtualizacaoApp(
              versaoInstalada: 'Versão 1.45.0 (51)',
              unico: estado,
              automaticaLigada: ligada,
              corridaAberta: false,
              textoFalha: textoFalha,
              onBotao: () {},
              onAutomatica: (_) {},
            ),
          ),
        ),
      );
    }

    testWidgets('pronta: UM botão instalar, texto uma vez só',
        (tester) async {
      await montar(
        tester,
        estado: unico(
          manual: EstadoBotaoAtualizacao.pronta,
          versaoNovaManual: '1.47.0',
          automatica: const EstadoAtualizacaoAutomatica(
            prontaCodigo: 53,
            prontaNome: '1.47.0',
          ),
        ),
      );
      expect(find.byWidgetPredicate((w) => w is FilledButton),
          findsOneWidget);
      expect(find.text('Instalar versão 1.47.0'), findsOneWidget);
      expect(find.textContaining('baixada e conferida'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsOneWidget);
    });

    testWidgets('cada estado tem exatamente um botão de ação',
        (tester) async {
      final estados = <EstadoUnicoAtualizacao>[
        unico(),
        unico(manual: EstadoBotaoAtualizacao.verificando),
        unico(manual: EstadoBotaoAtualizacao.atualizado),
        unico(
          manual: EstadoBotaoAtualizacao.disponivel,
          versaoNovaManual: '1.48.0',
        ),
        unico(
          automatica: const EstadoAtualizacaoAutomatica(
            baixandoCodigo: 54,
            baixandoNome: '1.48.0',
            baixandoPercentual: 42,
          ),
        ),
        unico(manual: EstadoBotaoAtualizacao.erro),
      ];
      for (final e in estados) {
        await montar(tester, estado: e);
        expect(find.byWidgetPredicate((w) => w is FilledButton),
            findsOneWidget,
            reason: 'estado ${e.estado} duplicou botão');
        expect(find.byType(SwitchListTile), findsOneWidget);
      }
    });

    testWidgets('baixando mostra percentual e barra uma vez',
        (tester) async {
      await montar(
        tester,
        estado: unico(
          automatica: const EstadoAtualizacaoAutomatica(
            baixandoCodigo: 54,
            baixandoNome: '1.48.0',
            baixandoPercentual: 42,
          ),
        ),
      );
      expect(find.text('Baixando… 42%'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });

    testWidgets('falha aparece uma vez e some quando há pronta',
        (tester) async {
      const falha = 'Não consegui baixar a atualização da última vez.';
      await montar(tester, estado: unico(), textoFalha: falha);
      expect(find.text(falha), findsOneWidget);
      await montar(
        tester,
        estado: unico(
          automatica: const EstadoAtualizacaoAutomatica(
            prontaCodigo: 53,
            prontaNome: '1.47.0',
          ),
        ),
        textoFalha: falha,
      );
      expect(find.text(falha), findsNothing);
      expect(find.text('Instalar versão 1.47.0'), findsOneWidget);
    });

    testWidgets('interruptor com texto curto nos dois lados',
        (tester) async {
      await montar(tester, estado: unico(), ligada: true);
      expect(
        find.textContaining('Verifica e baixa sozinha'),
        findsOneWidget,
      );
      await montar(tester, estado: unico(), ligada: false);
      expect(
        find.textContaining('Nada é baixado sozinho'),
        findsOneWidget,
      );
    });
  });
}
