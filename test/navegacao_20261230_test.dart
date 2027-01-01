import 'dart:io';

import 'package:controle/main.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/repository.dart';
import 'package:controle/services/textos.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/controle_repository_insert_if_absent_fake.dart';

/// Navegação 30/12 (mockup telas menores): 5 abas
/// Hoje · Corridas · Orçamento · Conta · Relatórios, barra
/// sempre visível, Hoje só resumo + 4 botões grandes,
/// Dirigindo e Lançamento do dia como telas internas,
/// Conta em seções fechadas por padrão.
class _Repo extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  @override
  Future<List<Lancamento>> listarLancamentos() async => [
    Lancamento(
      data: hojeIso(),
      bruto: 480.93,
      bonus: 50,
      km: 272.8,
      combustivel: 37.74,
    ),
  ];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();
  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}
  @override
  Future<List<Corrida>> listarCorridas(String data) async => const [];
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
  @override
  Future<List<Corrida>> listarTodasCorridas() async => const [];
  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {}
  @override
  Future<void> excluirCorrida(Corrida c) async {}
  @override
  Future<void> restaurarCorrida(Corrida c) async {}
  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {}
  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async => null;
  @override
  Future<List<FechamentoDia>> listarFechamentos() async => const [];
  @override
  Future<void> limparTodosDados() async {}
}

void main() {
  setUpAll(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('br.com.marcusaben.controle/storage'),
      (call) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('br.com.marcusaben.controle/leitura_corrida'),
      (call) async => null,
    );
  });

  test('rótulos das 5 abas nos textos padrão', () {
    final t = TextosApp.mesclar(null);
    expect(t.texto('nav.hoje'), 'Hoje');
    expect(t.texto('nav.corridas'), 'Corridas');
    expect(t.texto('nav.orcamento'), 'Orçamento');
    expect(t.texto('nav.conta'), 'Conta');
    expect(t.texto('nav.relatorios'), 'Relatórios');
  });

  testWidgets('Hoje: resumo + 4 botões grandes levam às abas', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final abas = <int>[];
    var lancamentos = 0;
    var dirigindo = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: Scaffold(
          body: TelaHoje(
            repo: _Repo(),
            aoAbrirAba: abas.add,
            aoAbrirLancamentos: () => lancamentos++,
            aoAbrirDirigindo: () => dirigindo++,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Resumo do dia reaproveitado, sem formulário nem histórico.
    expect(find.text('R\$ 493,19'), findsOneWidget);
    expect(find.text('Salvar dia'), findsNothing);
    // Meta com indicador (Marcus 30/12): valor, estado e
    // botão de alterar visíveis — bandeira não é enfeite.
    expect(find.byKey(const ValueKey('meta-alterar')), findsOneWidget);
    expect(find.textContaining('meta de hoje'), findsWidgets);
    // Paleta anterior: botão grande em superfície neutra,
    // sem o verde-azulado forte do tonal.
    final estilo = tester
        .widget<FilledButton>(
          find.byKey(const ValueKey('hoje-botao-orcamento')),
        )
        .style;
    expect(
      estilo?.backgroundColor?.resolve({}),
      temaControle(Brightness.dark).colorScheme.surface,
    );
    expect(find.text('Histórico'), findsNothing);

    for (final chave in [
      'hoje-botao-orcamento',
      'hoje-botao-corridas',
      'hoje-botao-relatorios',
      'hoje-botao-conta',
    ]) {
      final botao = find.byKey(ValueKey(chave));
      expect(botao, findsOneWidget, reason: chave);
      await tester.ensureVisible(botao);
      await tester.pump();
      await tester.tap(botao);
      await tester.pump();
    }
    // Orçamento, Corridas, Relatórios, Conta (por último).
    expect(abas, [2, 1, 3, 4]);

    await tester.tap(find.byKey(const ValueKey('hoje-atalho-lancamentos')));
    await tester.tap(find.byKey(const ValueKey('hoje-atalho-dirigindo')));
    await tester.pump();
    expect(lancamentos, 1);
    expect(dirigindo, 1);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });

  test('HomePage: ordem das abas, Conta como aba, Dirigindo interno', () {
    final fonte = File('lib/main.dart').readAsStringSync();
    final inicio = fonte.indexOf('Widget _home(BuildContext context)');
    final home = fonte.substring(inicio);
    final ordem = [
      home.indexOf('TelaHoje('),
      home.indexOf('TelaCorridas('),
      home.indexOf('TelaOrcamento('),
      home.indexOf('TelaRelatorios('),
      home.indexOf('TelaConta('),
    ];
    expect(ordem.every((i) => i >= 0), isTrue);
    expect(ordem, [...ordem]..sort());
    expect(home, contains('comoAba: true'));
    // Barra com as 5 abas, sem Dirigindo/Lançamentos como destino.
    final barra = home.substring(home.indexOf('NavigationBar('));
    for (final chave in [
      'nav.hoje',
      'nav.corridas',
      'nav.orcamento',
      'nav.relatorios',
      'nav.conta',
    ]) {
      expect(barra, contains(chave), reason: chave);
    }
    expect(barra, isNot(contains('nav.dirigindo')));
    expect(barra, isNot(contains('nav.lancamentos')));
    // Dirigindo e Lançamentos abrem por cima (tela interna).
    expect(fonte, contains('void _abrirDirigindo()'));
    expect(fonte, contains('void _abrirLancamentos()'));
    expect(fonte, contains('body: TelaDirigindo('));
  });

  test('Conta como aba não cria Scaffold/AppBar próprios', () {
    final fonte = File('lib/screens/tela_conta.dart').readAsStringSync();
    expect(fonte, contains('if (widget.comoAba) return conteudo;'));
    // Seções fechadas por padrão: nenhuma nasce aberta.
    expect(fonte, contains('final Set<String> _secoesAbertas = {};'));
  });
}
