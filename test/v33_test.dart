import 'package:controle/main.dart';
import 'package:controle/widgets/polimento.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// v33 — entrada estendida: Marcus achou a splash da v32
/// rápida demais. ~2,2s com pausa apreciável, toque pula e
/// reduzir animações continua saindo de imediato.
void main() {
  Widget envolver(Widget filho, {bool reduzir = false}) {
    return MaterialApp(
      theme: temaControle(Brightness.dark),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduzir),
        child: Scaffold(body: filho),
      ),
    );
  }

  testWidgets('splash dura ~2,05s: viva aos 1,5s, termina aos 2,1s', (
    tester,
  ) async {
    var terminou = false;
    await tester.pumpWidget(
      envolver(TelaSplash(aoTerminar: () => terminou = true)),
    );
    // Passos de 100ms: o relógio do teste anda quadro a quadro,
    // como no aparelho.
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(terminou, isFalse);
    expect(find.text('Controle Diário'), findsOneWidget);
    for (var i = 0; i < 10 && !terminou; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(terminou, isTrue);
  });

  testWidgets('toque na splash pula direto para a home', (tester) async {
    var terminou = false;
    await tester.pumpWidget(
      envolver(TelaSplash(aoTerminar: () => terminou = true)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(terminou, isFalse);
    await tester.tap(find.byType(TelaSplash));
    await tester.pump();
    expect(terminou, isTrue);
  });

  testWidgets('animações desaceleradas: número ainda conta aos 600ms', (
    tester,
  ) async {
    await tester.pumpWidget(
      envolver(
        NumeroAnimado(
          valor: 600,
          formatar: (v) => 'R\$ ${v.toStringAsFixed(2)}',
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Na v32 (600ms) já teria chegado; agora (1100ms) ainda não.
    expect(find.text('R\$ 600.00'), findsNothing);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('R\$ 600.00'), findsOneWidget);
  });

  testWidgets('entrada de card ainda anima aos 400ms', (tester) async {
    await tester.pumpWidget(
      envolver(const EntradaSuave(indice: 0, child: Text('card'))),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final fade = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(EntradaSuave),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fade.opacity.value, lessThan(1));
    await tester.pumpAndSettle();
    final fim = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(EntradaSuave),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fim.opacity.value, 1);
  });

  testWidgets('reduzir animações continua saindo de imediato', (tester) async {
    var terminou = false;
    await tester.pumpWidget(
      envolver(TelaSplash(aoTerminar: () => terminou = true), reduzir: true),
    );
    await tester.pump();
    expect(terminou, isTrue);
  });
}
