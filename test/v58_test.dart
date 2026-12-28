import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/relatorios.dart';
import 'package:controle/widgets/graficos.dart';
import 'package:controle/widgets/polimento.dart';

/// v58: barra inferior como limite físico (Marcus 25/12:
/// "ela não deveria ser um limite?"). Conteúdo nunca rola
/// atrás da barra do sistema nem da barra de abas; último
/// item sempre alcançável acima dela.
void main() {
  testWidgets('LimiteInferior encerra a rolagem acima da barra '
      'do sistema', (tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(padding: const EdgeInsets.only(bottom: 48)),
          child: child!,
        ),
        home: Scaffold(
          body: LimiteInferior(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                for (var i = 0; i < 30; i++)
                  SizedBox(height: 60, child: Text('item $i')),
              ],
            ),
          ),
        ),
      ),
    );
    // Viewport da lista para 48px acima do fim da tela.
    final lista = tester.getRect(find.byType(ListView));
    expect(lista.bottom, 600 - 48);
    // Último item alcançável e inteiro acima da barra.
    await tester.scrollUntilVisible(find.text('item 29'), 200);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('item 29')).bottom, lessThanOrEqualTo(552));
  });

  testWidgets('abas: corpo para na barra de navegação do app', (tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 60, child: Text('item $i')),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'A'),
              NavigationDestination(icon: Icon(Icons.mic), label: 'B'),
            ],
          ),
        ),
      ),
    );
    final lista = tester.getRect(find.byType(ListView));
    final barra = tester.getRect(find.byType(NavigationBar));
    expect(lista.bottom, barra.top);
    await tester.scrollUntilVisible(find.text('item 29'), 200);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('item 29')).bottom,
      lessThanOrEqualTo(barra.top),
    );
  });

  group('graficos (v58)', () {
    PeriodoResumo periodo(String label,
        {double liquido = 0, double bruto = 0, double gasto = 0,
        double km = 0, int dias = 1}) {
      return PeriodoResumo(label, label)
        ..liquido = liquido
        ..bruto = bruto
        ..gasto = gasto
        ..km = km
        ..brutoApps = bruto
        ..diasCompletos = dias;
    }

    test('pontos so de periodo ativo completo, com R\$/km', () {
      final pontos = pontosGrafico([
        periodo('01/12', liquido: 100, bruto: 200, gasto: 100, km: 50),
        periodo('02/12'),
        periodo('03/12', liquido: -20, bruto: 80, gasto: 100, km: 40),
      ]);
      expect(pontos.length, 2);
      expect(pontos.first.appsKm, 4);
      expect(pontos.last.liquido, -20);
    });

    test('sinal nunca so por cor', () {
      expect(rotuloSinal(150), contains('▲'));
      expect(rotuloSinal(-30), contains('▼'));
      expect(rotuloSinal(-30), contains('-'));
    });

    testWidgets('card de resumo mostra total, barras e R\$/km',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CardResumoImagem(
              intervalo: '01/12/26 a 07/12/26',
              liquidoTotal: 850,
              brutoTotal: 1400,
              gastoTotal: 550,
              kmTotal: 620,
              pontos: [
                PontoGrafico(rotulo: '01/12', liquido: 300, bruto: 500,
                    gasto: 200, appsKm: 2.5),
                PontoGrafico(rotulo: '02/12', liquido: -50, bruto: 200,
                    gasto: 250, appsKm: 1.8),
              ],
            ),
          ),
        ),
      );
      expect(find.textContaining('▲'), findsWidgets);
      expect(find.textContaining('▼'), findsWidgets);
      expect(find.textContaining('R\$/km'), findsOneWidget);
      expect(tester.getSize(find.byType(CardResumoImagem)),
          const Size(360, 450));
    });

    test('texto do resumo traz os mesmos numeros', () {
      final texto = textoResumo(
        intervalo: 'semana',
        liquidoTotal: 100,
        brutoTotal: 300,
        gastoTotal: 200,
        kmTotal: 120,
        pontos: const [
          PontoGrafico(rotulo: '01/12', liquido: 100, bruto: 300,
              gasto: 200, appsKm: 2.5),
        ],
      );
      expect(texto, contains('▲'));
      expect(texto, contains('01/12'));
    });
  });
}
