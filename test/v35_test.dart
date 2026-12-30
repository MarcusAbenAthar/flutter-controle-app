import 'package:controle/main.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';
import 'package:controle/widgets/polimento.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// v35 — coreografia de entrada em quatro tempos (ponto,
/// construção, crescimento, assinatura) e número crítico da
/// home sem contagem animada. Aprovado pelo Marcus (24/12).
class _RepoHoje extends ControleRepository with ControleRepositoryInsertIfAbsentFake {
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
    messenger.setMockMethodCallHandler(
      const MethodChannel('br.com.marcusaben.controle/voz'),
      (call) async => switch (call.method) {
        'sdkInt' => 35,
        'appFunctionsDisponivel' => false,
        _ => null,
      },
    );
  });

  Widget envolver(Widget filho, {bool reduzir = false}) {
    return MaterialApp(
      theme: temaControle(Brightness.dark),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduzir),
        child: Scaffold(body: filho),
      ),
    );
  }

  Future<void> andar(WidgetTester tester, int ms) async {
    // Relógio quadro a quadro, como no aparelho.
    for (var feito = 0; feito < ms; feito += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  double opacidade(WidgetTester tester, String chave) =>
      tester.widget<Opacity>(find.byKey(ValueKey(chave))).opacity;

  LogoMarca logo(WidgetTester tester) =>
      tester.widget<LogoMarca>(find.byKey(const ValueKey('splash-logo')));

  testWidgets('quatro tempos: ponto, construção, crescimento, assinatura', (
    tester,
  ) async {
    var terminou = false;
    await tester.pumpWidget(
      envolver(TelaSplash(aoTerminar: () => terminou = true)),
    );

    // 1. Surgimento (~200ms): ponto verde aceso, nada da marca
    // nem da assinatura ainda.
    await andar(tester, 200);
    expect(opacidade(tester, 'splash-ponto'), greaterThan(0.5));
    expect(logo(tester).circulo, 0);
    expect(opacidade(tester, 'splash-kicker'), 0);
    expect(opacidade(tester, 'splash-nome'), 0);

    // 2. Construção (~900ms): círculo quase pronto, gráfico
    // desenhando, ponto já sumiu, assinatura ainda não.
    await andar(tester, 700);
    expect(find.byKey(const ValueKey('splash-ponto')), findsNothing);
    expect(logo(tester).circulo, greaterThan(0.9));
    expect(logo(tester).grafico, inInclusiveRange(0.05, 0.95));
    expect(logo(tester).viagem, isNull);
    expect(opacidade(tester, 'splash-nome'), 0);

    // 3. Crescimento (~1300ms): luz percorrendo o gráfico,
    // seta ainda se formando, sem clarão ainda.
    await andar(tester, 400);
    expect(logo(tester).grafico, 1);
    expect(logo(tester).viagem, inInclusiveRange(0.05, 0.95));
    expect(logo(tester).brilhoPonta, 0);

    // 4. Assinatura (~1800ms): clarão na ponta, kicker visível,
    // nome ainda entrando; splash não terminou.
    await andar(tester, 500);
    expect(logo(tester).seta, 1);
    expect(logo(tester).brilhoPonta, inInclusiveRange(0.05, 0.95));
    expect(opacidade(tester, 'splash-kicker'), greaterThan(0.9));
    expect(opacidade(tester, 'splash-nome'), inInclusiveRange(0.05, 0.95));
    expect(terminou, isFalse);

    // Fim da coreografia aos 2,05s (+ fade de 400ms na home).
    await andar(tester, 400);
    expect(opacidade(tester, 'splash-nome'), 1);
    expect(terminou, isTrue);
  });

  testWidgets('toque durante a coreografia pula direto', (tester) async {
    var terminou = false;
    await tester.pumpWidget(
      envolver(TelaSplash(aoTerminar: () => terminou = true)),
    );
    await andar(tester, 600);
    expect(terminou, isFalse);
    await tester.tap(find.byType(TelaSplash));
    await tester.pump();
    expect(terminou, isTrue);
  });

  testWidgets('reduzir animações: estado final e saída imediata', (
    tester,
  ) async {
    var terminou = false;
    await tester.pumpWidget(
      envolver(TelaSplash(aoTerminar: () => terminou = true), reduzir: true),
    );
    await tester.pump();
    expect(terminou, isTrue);
    expect(opacidade(tester, 'splash-kicker'), 1);
    expect(opacidade(tester, 'splash-nome'), 1);
    expect(logo(tester).circulo, 1);
    expect(logo(tester).grafico, 1);
    expect(logo(tester).seta, 1);
  });

  testWidgets('número crítico da home aparece direto, sem contagem', (
    tester,
  ) async {
    await tester.pumpWidget(envolver(TelaLancamentos(repo: _RepoHoje())));
    // Quadros para carregar os dados (300ms); nada de esperar
    // a contagem de 1,1s das telas secundárias.
    await andar(tester, 300);
    // Líquido de hoje: 480,93 + 50 − 37,74 = 493,19, já final.
    expect(find.text('R\$ 493,19'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TelaLancamentos),
        matching: find.byType(NumeroAnimado),
      ),
      findsNothing,
    );
    // "Quanto falta" também legível no mesmo quadro.
    expect(
      find.text('Perto da meta de hoje: R\$ 600,00 • 82% • faltam R\$ 106,81'),
      findsOneWidget,
    );
    await tester.pumpWidget(envolver(const SizedBox()));
  });

  testWidgets('aba inicial sem fade; secundária continua animada', (
    tester,
  ) async {
    await tester.pumpWidget(
      envolver(
        const AbaAnimada(ativa: true, animada: false, child: Text('home')),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(AbaAnimada),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    await tester.pumpWidget(
      envolver(const AbaAnimada(ativa: true, child: Text('relatórios'))),
    );
    expect(
      find.descendant(
        of: find.byType(AbaAnimada),
        matching: find.byType(FadeTransition),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
  });
}
