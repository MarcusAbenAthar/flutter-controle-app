
import 'package:controle/main.dart';
import 'package:controle/widgets/temas.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_conta.dart';
import 'package:controle/screens/tela_dirigindo.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fontes_preview.dart';
import 'helpers/preview_golden_assertion.dart';

/// Previews da v13 (golden) das telas não alteradas depois
/// (lançamentos/relatórios: ver previews_v15_test.dart), claro e
/// escuro, com fonte
/// real (Roboto do cache do Flutter) em vez dos blocos do golden
/// padrão. Rodar com --update-goldens para regenerar previews-v13/.
class _RepoFake extends ControleRepository with ControleRepositoryInsertIfAbsentFake {
  final dias = <Lancamento>[
    const Lancamento(
      data: '2026-12-21',
      bruto: 284.52,
      km: 172,
      combustivel: 88.32,
    ),
    const Lancamento(
      data: '2026-12-20',
      bruto: 702.83,
      km: 294.5,
      combustivel: 90.96,
      alimentacao: 35,
    ),
    const Lancamento(
      data: '2026-12-19',
      bruto: 612.40,
      km: 268,
      combustivel: 84.10,
      alimentacao: 28,
    ),
    const Lancamento(
      data: '2026-12-18',
      bruto: 455.90,
      km: 201,
      combustivel: 66.50,
      outros: 12,
    ),
    const Lancamento(
      data: '2026-12-17',
      bruto: 398.75,
      km: 183,
      combustivel: 59.20,
      alimentacao: 22,
    ),
    const Lancamento(
      data: '2026-12-16',
      bruto: 521.30,
      km: 230,
      combustivel: 74.00,
      bonus: 40,
    ),
  ];

  @override
  Future<List<Lancamento>> listarLancamentos() async => dias;
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();
  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}
  @override
  Future<List<Corrida>> listarCorridas(String data) async => const [
    Corrida(data: '2026-12-21', hora: '07:12', valor: 31.80),
    Corrida(data: '2026-12-21', hora: '08:03', valor: 42.00),
  ];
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
      const MethodChannel('br.com.marcusaben.controle/voz'),
      (call) async => switch (call.method) {
        'sdkInt' => 35,
        'appFunctionsDisponivel' => false,
        _ => null,
      },
    );
  });

  Future<void> foto(
    WidgetTester tester,
    String nome,
    Brightness brilho,
    Widget tela,
  ) async {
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
    await expectPreviewGolden(
      finder: find.byType(MaterialApp),
      goldenPath: '../previews-v13/$nome.png',
      testFile: 'previews_v13_test.dart',
    );
  }

  for (final (sufixo, brilho) in [
    ('escuro', Brightness.dark),
    ('claro', Brightness.light),
  ]) {
    testWidgets('preview orcamento $sufixo', (tester) async {
      await foto(
        tester,
        'orcamento-$sufixo',
        brilho,
        Scaffold(
          appBar: AppBar(titleSpacing: 20, title: const CabecalhoMarca()),
          body: TelaOrcamento(repo: repo),
        ),
      );
    });
    testWidgets('preview dirigindo $sufixo', (tester) async {
      await foto(
        tester,
        'dirigindo-$sufixo',
        brilho,
        Scaffold(
          appBar: AppBar(titleSpacing: 20, title: const CabecalhoMarca()),
          body: TelaDirigindo(repo: repo, versaoDados: versao),
        ),
      );
    });
    testWidgets('preview conta $sufixo', (tester) async {
      temaModo.value = brilho == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light;
      await foto(
        tester,
        'conta-$sufixo',
        brilho,
        TelaConta(
          repo: repo,
          versaoDados: versao,
          temaModo: temaModo,
          temaPaleta: ValueNotifier(PaletaTema.padrao),
        ),
      );
    });
  }
}
