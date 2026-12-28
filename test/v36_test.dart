import 'package:controle/main.dart';
import 'package:controle/widgets/polimento.dart';
import 'package:controle/widgets/temas.dart';
import 'package:controle/widgets/adaptacoes.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// v36 — logo maior na entrada (200→280dp, 1,4x), pedido do
/// Marcus após aprovar a coreografia da v35. Tempos, toque
/// para pular e redução de animações intactos.
void main() {
  Future<double> tamanhoLogoEm(WidgetTester tester, Size tela) async {
    tester.view.physicalSize = tela;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: TelaSplash(aoTerminar: () {}),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final logo = tester.widget<LogoMarca>(
      find.byKey(const ValueKey('splash-logo')),
    );
    expect(tester.takeException(), isNull);
    // Desmonta para não deixar a coreografia rodando.
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    return logo.tamanho;
  }

  testWidgets('logo da entrada tem 280dp em tela comum', (tester) async {
    expect(await tamanhoLogoEm(tester, const Size(393, 852)), 280);
  });

  testWidgets('logo encolhe sem estourar em tela menor', (tester) async {
    final tamanho = await tamanhoLogoEm(tester, const Size(320, 568));
    expect(tamanho, lessThan(280));
    expect(tamanho, greaterThan(200));
  });

  test('automático: claro 06h–18h, escuro à noite', () {
    expect(temaAutomaticoParaHora(5), ThemeMode.dark);
    expect(temaAutomaticoParaHora(6), ThemeMode.light);
    expect(temaAutomaticoParaHora(12), ThemeMode.light);
    expect(temaAutomaticoParaHora(17), ThemeMode.light);
    expect(temaAutomaticoParaHora(18), ThemeMode.dark);
    expect(temaAutomaticoParaHora(23), ThemeMode.dark);
    expect(temaAutomaticoParaHora(0), ThemeMode.dark);
  });

  test('manual manda sobre o relógio; legado sistema vira automático', () {
    final noite = DateTime(2026, 12, 24, 22);
    final dia = DateTime(2026, 12, 24, 10);
    expect(temaEfetivo(ThemeMode.light, noite), ThemeMode.light);
    expect(temaEfetivo(ThemeMode.dark, dia), ThemeMode.dark);
    expect(temaEfetivo(ThemeMode.system, dia), ThemeMode.light);
    expect(temaEfetivo(ThemeMode.system, noite), ThemeMode.dark);
    expect(temaModoDe('sistema'), ThemeMode.system);
    expect(temaModoDe('automatico'), ThemeMode.system);
    expect(temaModoNome(ThemeMode.system), 'automatico');
  });

  test('contraste da notificação oposta nos dois temas', () {
    double luminancia(Color c) {
      double canal(double v) => v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
    }

    double contraste(Color a, Color b) {
      final la = luminancia(a), lb = luminancia(b);
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    // App claro -> notificação escura (#0F1115, título #F2F5F7,
    // texto #C7D3DE); app escuro -> clara (#F2F5F7, título
    // #12202B, texto #3D4C5C). Mesmas cores do Java.
    expect(
      contraste(const Color(0xFFF2F5F7), const Color(0xFF0F1115)),
      greaterThan(7),
    );
    expect(
      contraste(const Color(0xFFC7D3DE), const Color(0xFF0F1115)),
      greaterThan(7),
    );
    expect(
      contraste(const Color(0xFF12202B), const Color(0xFFF2F5F7)),
      greaterThan(7),
    );
    expect(
      contraste(const Color(0xFF3D4C5C), const Color(0xFFF2F5F7)),
      greaterThan(7),
    );
  });

  test('6 paletas, clara e escura, contraste de texto >= 4.5', () {
    double luminancia(Color c) {
      double canal(double v) => v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
    }

    double contraste(Color a, Color b) {
      final la = luminancia(a), lb = luminancia(b);
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    expect(PaletaTema.values.length, 6);
    for (final paleta in PaletaTema.values) {
      for (final escuro in [true, false]) {
        final c = coresDaPaleta(paleta, escuro);
        expect(
          contraste(c.texto, c.fundo),
          greaterThanOrEqualTo(4.5),
          reason: '${paleta.nome} escuro=$escuro texto/fundo',
        );
        expect(
          contraste(c.texto, c.superficie),
          greaterThanOrEqualTo(4.5),
          reason: '${paleta.nome} escuro=$escuro texto/superfície',
        );
        expect(
          contraste(c.sobrePrimario, c.primario),
          greaterThanOrEqualTo(4.5),
          reason: '${paleta.nome} escuro=$escuro botão',
        );
        // Notificação oposta: texto do brilho contrário sobre o
        // fundo contrário também passa.
        final oposta = coresDaPaleta(paleta, !escuro);
        expect(
          contraste(oposta.texto, oposta.fundo),
          greaterThanOrEqualTo(7),
          reason: '${paleta.nome} notificação oposta',
        );
      }
    }
  });

  test('daltonismo: azul/laranja e símbolo no sinal', () {
    for (final escuro in [true, false]) {
      final c = coresDaPaleta(PaletaTema.daltonismo, escuro);
      expect(c.sinalComSimbolo, isTrue);
      // Lucro azul (B>R), prejuízo laranja (R>B): distinguível
      // sem depender de vermelho×verde.
      expect(c.lucro.b, greaterThan(c.lucro.r));
      expect(c.prejuizo.r, greaterThan(c.prejuizo.b));
      final cores = CoresControle.de(c);
      expect(cores.prefixoSinal(10), '▲ +');
      expect(cores.prefixoSinal(-10), '▼ ');
      expect(cores.prefixoSinal(0), '');
    }
    final padrao = CoresControle.de(coresDaPaleta(PaletaTema.padrao, true));
    expect(padrao.prefixoSinal(10), '');
  });

  test('paleta persiste por id e volta do id', () {
    for (final p in PaletaTema.values) {
      expect(PaletaTema.de(p.id), p);
    }
    expect(PaletaTema.de('inexistente'), PaletaTema.padrao);
    expect(PaletaTema.de(null), PaletaTema.padrao);
  });

  test('adaptações: desligadas por padrão, persistem em JSON', () {
    const padrao = Adaptacoes();
    expect(padrao.algumaLigada, isFalse);
    const ligadas = Adaptacoes(
      fonteMaior: true,
      escalaFonte: 1.45,
      semClarao: true,
      infoCentro: true,
      botoesGrandes: true,
      acaoPolegar: true,
      fonteLimpa: true,
      fluxoSimples: true,
      canaisDuplos: true,
    );
    final volta = Adaptacoes.deJson(ligadas.paraJson());
    expect(volta.algumaLigada, isTrue);
    expect(volta.escalaFonte, 1.45);
    expect(volta.semClarao, isTrue);
    expect(volta.canaisDuplos, isTrue);
    expect(Adaptacoes.deJson(null).algumaLigada, isFalse);
    expect(Adaptacoes.deJson('lixo').algumaLigada, isFalse);
  });

  test('botões grandes e fonte limpa mudam o tema de verdade', () {
    final normal = temaControle(Brightness.dark);
    final adaptado = temaControle(
      Brightness.dark,
      PaletaTema.padrao,
      const Adaptacoes(botoesGrandes: true, fonteLimpa: true),
    );
    expect(
      adaptado.filledButtonTheme.style!.minimumSize!.resolve({})!.height,
      greaterThan(
        normal.filledButtonTheme.style!.minimumSize!.resolve({})!.height,
      ),
    );
    expect(adaptado.textTheme.bodyMedium!.letterSpacing, isNotNull);
    expect(
      adaptado.textTheme.bodyMedium!.height,
      greaterThan(normal.textTheme.bodyMedium!.height!),
    );
  });

  testWidgets('sem clarão: splash sem clarão na ponta da seta', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: TelaSplash(aoTerminar: () {}, semClarao: true),
      ),
    );
    for (var feito = 0; feito < 1800; feito += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final logo = tester.widget<LogoMarca>(
      find.byKey(const ValueKey('splash-logo')),
    );
    expect(logo.brilhoPonta, 0);
    expect(logo.seta, 1);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });

  test('coreografia mantém os 2,05s + fade da v35', () {
    expect(TemposSplash.total, const Duration(milliseconds: 2050));
    expect(TemposSplash.circuloInicio, 300);
    expect(TemposSplash.nomeFim, 1960);
  });
}
