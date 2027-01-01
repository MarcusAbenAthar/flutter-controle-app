import 'package:controle/main.dart';
import 'package:controle/widgets/polimento.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fontes_preview.dart';

/// v32 — polimento visual: splash com logo desenhada, entrada
/// escalonada, número/barra animados e respeito ao "reduzir
/// animações" do sistema. Nada de comportamento/dado muda.
Future<void> _fontes() async {
  await carregarFontesPreview();
}

void main() {
  setUpAll(_fontes);
  Widget envolver(Widget filho, {bool reduzir = false}) {
    return MaterialApp(
      theme: temaControle(Brightness.dark),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduzir),
        child: Scaffold(body: filho),
      ),
    );
  }

  testWidgets('splash mostra logo grande e nome, termina sozinha',
      (tester) async {
    var terminou = false;
    await tester.pumpWidget(envolver(
      TelaSplash(aoTerminar: () => terminou = true),
    ));
    expect(find.byType(LogoMarca), findsOneWidget);
    expect(find.text('Controle Diário'), findsOneWidget);
    expect(find.text('CONTROLE FINANCEIRO'), findsOneWidget);
    expect(terminou, isFalse);
    await tester.pumpAndSettle();
    expect(terminou, isTrue);
  });

  testWidgets('splash com reduzir animações sai de imediato',
      (tester) async {
    var terminou = false;
    await tester.pumpWidget(envolver(
      TelaSplash(aoTerminar: () => terminou = true),
      reduzir: true,
    ));
    await tester.pump();
    expect(terminou, isTrue);
    expect(find.text('Controle Diário'), findsOneWidget);
  });

  testWidgets('logo desenha parcial e completa sem erro',
      (tester) async {
    await tester.pumpWidget(envolver(
      const Column(children: [
        LogoMarca(tamanho: 100, progresso: 0.3),
        LogoMarca(tamanho: 100, progresso: 1),
      ]),
    ));
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('entrada escalonada termina visível', (tester) async {
    await tester.pumpWidget(envolver(
      const Column(children: [
        EntradaSuave(indice: 0, child: Text('um')),
        EntradaSuave(indice: 4, child: Text('cinco')),
      ]),
    ));
    await tester.pumpAndSettle();
    final opacidades = tester
        .widgetList<FadeTransition>(find.descendant(
            of: find.byType(EntradaSuave),
            matching: find.byType(FadeTransition)))
        .map((f) => f.opacity.value);
    expect(opacidades.every((o) => o == 1), isTrue);
  });

  testWidgets('entrada com reduzir animações é direta',
      (tester) async {
    await tester.pumpWidget(envolver(
      const EntradaSuave(indice: 3, child: Text('direto')),
      reduzir: true,
    ));
    expect(find.text('direto'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(EntradaSuave),
            matching: find.byType(FadeTransition)),
        findsNothing);
  });

  testWidgets('número animado chega no valor formatado',
      (tester) async {
    await tester.pumpWidget(envolver(
      NumeroAnimado(
        valor: 450.98,
        formatar: (v) => 'R\$ ${v.toStringAsFixed(2)}',
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.text('R\$ 450.98'), findsOneWidget);
  });

  testWidgets('número com reduzir animações mostra direto',
      (tester) async {
    await tester.pumpWidget(envolver(
      NumeroAnimado(
        valor: 110,
        formatar: (v) => 'R\$ ${v.toStringAsFixed(2)}',
      ),
      reduzir: true,
    ));
    expect(find.text('R\$ 110.00'), findsOneWidget);
  });

  testWidgets('barra de progresso anima até a fração',
      (tester) async {
    await tester.pumpWidget(envolver(
      const BarraProgressoAnimada(
        fracao: 0.55,
        cor: Colors.teal,
        fundo: Colors.grey,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1400));
    final barra = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator));
    expect(barra.value, closeTo(0.55, 0.001));
  });

  testWidgets('esqueleto de carregamento monta sem erro',
      (tester) async {
    await tester.pumpWidget(envolver(const EsqueletoCarregamento()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Card), findsWidgets);
    expect(tester.takeException(), isNull);
    // Desmonta para não deixar o pulso rodando no teste.
    await tester.pumpWidget(envolver(const SizedBox()));
  });

  for (final (sufixo, brilho) in [
    ('escuro', Brightness.dark),
    ('claro', Brightness.light)
  ]) {
    testWidgets('preview splash $sufixo', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaControle(brilho),
        home: TelaSplash(aoTerminar: () {}),
      ));
      await tester.pumpAndSettle();
      if (goldenComparavel('../previews-v32/splash-$sufixo.png')) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../previews-v32/splash-$sufixo.png'),
        );
      }
    });
  }

  testWidgets('aba animada só anima quando vira ativa',
      (tester) async {
    Widget montar(bool ativa) => envolver(
          AbaAnimada(ativa: ativa, child: const Text('aba')),
        );
    await tester.pumpWidget(montar(false));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(montar(true));
    await tester.pumpAndSettle();
    final fade = tester.widget<FadeTransition>(find.descendant(
        of: find.byType(AbaAnimada),
        matching: find.byType(FadeTransition)));
    expect(fade.opacity.value, 1);
  });
}
