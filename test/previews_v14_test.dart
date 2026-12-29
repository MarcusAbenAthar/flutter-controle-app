import 'package:controle/main.dart';
import 'package:controle/widgets/temas.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_conta.dart';
import 'package:controle/screens/tela_onboarding.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fontes_preview.dart';
import 'helpers/golden_tolerance_comparator.dart';
import 'helpers/preview_golden_assertion.dart';

/// Previews da v14 (golden): onboarding e Conta (leitura/backup).
/// Rodar com --update-goldens para regenerar previews-v14/.
class _RepoFake extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  @override
  Future<List<Lancamento>> listarLancamentos() async => const [];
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
  Future<List<Corrida>> listarTodasCorridas() async => const [
    Corrida(
      data: '2026-12-21',
      hora: '14:32',
      valor: 36.75,
      origem: 'Uber',
      id: 'auto-1-Uber',
      automatica: true,
      sessaoId: 's1-Uber',
      kmIda: 1.5,
      kmDestino: 12,
      paradas: 1,
      bairroDestino: 'Taquaral',
      cidadeDestino: 'Campinas',
      ufDestino: 'SP',
    ),
  ];
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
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

Future<void> _fontes() async {
  await carregarFontesPreview();
}

void main() {
  final repo = _RepoFake();
  final versao = ValueNotifier<int>(0);
  final temaModo = ValueNotifier<ThemeMode>(ThemeMode.dark);

  setUpAll(() async {
    await _fontes();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('br.com.marcusaben.controle/storage'),
      (call) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('br.com.marcusaben.controle/leitura_corrida'),
      (call) async => switch (call.method) {
        'status' => true,
        'drenarFila' => '[]',
        _ => null,
      },
    );
  });

  Future<void> foto(
    WidgetTester tester,
    String nome,
    Brightness brilho,
    Widget tela, {
    double rolar = 0,
    bool tolerarRasterizacao = false,
  }) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaControle(brilho),
        home: tela,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    if (rolar > 0) {
      // Não depender da altura acumulada das seções anteriores:
      // mudanças na Conta não devem deslocar o alvo do preview.
      // v57: a seção inicia recolhida. Abrir o Semantics do cabeçalho
      // expansível (não o Semantics do Switch de monitoramento) e provar
      // que a expansão ocorreu antes de capturar o Golden.
      final leitura = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            (widget.properties.label ?? '').startsWith(
              'Leitura automática de corrida',
            ),
      );
      await tester.scrollUntilVisible(
        leitura,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(leitura, findsOneWidget);
      expect(
        tester.widget<Semantics>(leitura).properties.expanded,
        isNot(true),
      );
      await tester.ensureVisible(leitura);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(leitura);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester.widget<Semantics>(leitura).properties.expanded,
        isTrue,
        reason: 'A seção de leitura precisa estar expandida no Golden.',
      );

      // O preview v14 representa o conteúdo de privacidade dentro da
      // seção Leitura. Essa subseção também é recolhida por padrão.
      final privacidade = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            (widget.properties.label ?? '').startsWith(
              'Como funciona e privacidade',
            ),
      );
      await tester.scrollUntilVisible(
        privacidade,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(privacidade, findsOneWidget);
      expect(
        tester.widget<Semantics>(privacidade).properties.expanded,
        isNot(true),
      );
      await tester.ensureVisible(privacidade);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(privacidade);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester.widget<Semantics>(privacidade).properties.expanded,
        isTrue,
        reason: 'A subseção de privacidade precisa estar expandida no Golden.',
      );
    }
    if (tolerarRasterizacao) {
      await expectPreviewGolden(
        finder: find.byType(MaterialApp),
        goldenPath: '../previews-v14/$nome.png',
        testFile: 'previews_v14_test.dart',
      );
    } else if (goldenComparavel('../previews-v14/$nome.png')) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../previews-v14/$nome.png'),
      );
    }
  }

  for (final (sufixo, brilho) in [
    ('escuro', Brightness.dark),
    ('claro', Brightness.light),
  ]) {
    testWidgets('preview onboarding $sufixo', (tester) async {
      temaModo.value = brilho == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light;
      await foto(
        tester,
        'onboarding-$sufixo',
        brilho,
        TelaOnboarding(repo: repo, aoConcluir: () {}),
        tolerarRasterizacao: true,
      );
    });
    testWidgets('preview conta leitura backup $sufixo', (tester) async {
      temaModo.value = brilho == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light;
      final comparadorOriginal = goldenFileComparator;
      goldenFileComparator = GoldenToleranceLocalFileComparator(
        Uri.base.resolve('test/previews_v14_test.dart'),
        // A faixa inferior contém os valores/indicadores apresentados
        // pelo painel de dados da Conta. Ela é RGBA-exata; a tolerância
        // não pode mascarar alteração nesses dados.
        protectedRegions: const [
          GoldenProtectedRegion(
            Rect.fromLTWH(20, 470, 353, 172),
          ),
        ],
      );
      try {
        await foto(
          tester,
          'conta-leitura-backup-$sufixo',
          brilho,
          TelaConta(
            repo: repo,
            versaoDados: versao,
            temaModo: temaModo,
            temaPaleta: ValueNotifier(PaletaTema.padrao),
          ),
          rolar: 1750,
        );
      } finally {
        goldenFileComparator = comparadorOriginal;
      }
    });
  }
}
