import 'dart:io';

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
import 'helpers/golden_comparator_tolerante.dart';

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
    bool toleranciaExperimental = false,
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
      await tester.drag(find.byType(ListView), Offset(0, -rolar));
      await tester.pump(const Duration(milliseconds: 400));
    }
    if (goldenComparavel('../previews-v14/$nome.png')) {
      if (toleranciaExperimental) {
        // Uso restrito ao onboarding, sem valores financeiros.
        // Telas com valores e métricas permanecem no comparador estrito.
        final comparadorOriginal = goldenFileComparator;
        goldenFileComparator = TolerantLocalFileComparator(
          Uri.file(
            '${Directory.current.path}/test/previews_v14_test.dart',
          ),
          maxChannelDelta: 8,
          maxDifferentPixelRatio: 0.01,
        );
        try {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('../previews-v14/$nome.png'),
          );
        } finally {
          goldenFileComparator = comparadorOriginal;
        }
      } else {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../previews-v14/$nome.png'),
        );
      }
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
        toleranciaExperimental: true,
      );
    });
    testWidgets('preview conta leitura backup $sufixo', (tester) async {
      temaModo.value = brilho == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light;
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
    });
  }
}
