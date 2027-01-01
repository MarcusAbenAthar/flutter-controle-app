import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/main.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/widgets/notificacao_estado.dart';

/// v47: persistente com estado num relance (símbolo + cor,
/// título direto, uma linha, ação sempre visível), small icon
/// com respiro e "Corrida anotada" continua oposta ao tema
/// vigente em todas as paletas, incluindo troca automática.
void main() {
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

  const paletas = [
    'padrao',
    'azul_noite',
    'ambar',
    'grafite',
    'daltonismo',
    'alto_contraste',
  ];

  group('persistente: ligado x desligado num relance (v47)', () {
    test('símbolo, título e ação diferem por estado', () {
      for (final paleta in paletas) {
        for (final escuro in [true, false]) {
          final ligado = estadoPersistente(
              ligado: true, paleta: paleta, appEscuro: escuro);
          final desligado = estadoPersistente(
              ligado: false, paleta: paleta, appEscuro: escuro);
          expect(ligado.simbolo, '●');
          expect(desligado.simbolo, '○');
          expect(ligado.titulo, 'Monitoramento ligado');
          expect(desligado.titulo, 'Monitoramento desligado');
          expect(desligado.acao, 'Ligar monitoramento');
          expect(ligado.acao, 'Desligar monitoramento');
          // Nunca só cor: símbolo difere E cor difere.
          expect(ligado.corSimbolo, isNot(desligado.corSimbolo),
              reason: '$paleta escuro=$escuro');
        }
      }
    });

    test('cor do acento visível no fundo do sistema (v49)', () {
      // Persistente padrão do Android: fundo é do sistema
      // (claro no tema claro, escuro no escuro); o acento
      // precisa se destacar nos dois.
      for (final paleta in paletas) {
        for (final escuro in [true, false]) {
          for (final ligado in [true, false]) {
            final e = estadoPersistente(
                ligado: ligado, paleta: paleta, appEscuro: escuro);
            final fundo = escuro
                ? const Color(0xFF1C1B1F)
                : const Color(0xFFFFFFFF);
            expect(contraste(e.corSimbolo, fundo),
                greaterThanOrEqualTo(3.0),
                reason: '$paleta escuro=$escuro ligado=$ligado acento');
          }
        }
      }
    });

    test('notificação própria nova nunca vira corrida', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            '○ Monitoramento desligado',
            'Nenhuma tela está sendo lida.',
            'Ligar monitoramento',
            'Entrega ⸱ Comfort',
            '19 min • 8,0 km',
          ]),
          isNull);
      expect(
          interpretarTela('com.app99.driver', [
            '● Monitoramento ligado',
            'Esperando a próxima corrida aceita na Uber/99.',
            'Desligar monitoramento',
          ]),
          isNull);
    });
  });

  group('Corrida anotada oposta ao tema vigente (v36/v47)', () {
    test('direção oposta e contraste >= 4.5 em todas as paletas', () {
      for (final paleta in paletas) {
        final appClaro = coresAnotadaOposta(paleta, false);
        final appEscuro = coresAnotadaOposta(paleta, true);
        // App claro -> notificação escura; app escuro -> clara.
        expect(luminancia(appClaro.fundo), lessThan(0.05),
            reason: '$paleta oposta escura');
        expect(luminancia(appEscuro.fundo), greaterThan(0.5),
            reason: '$paleta oposta clara');
        for (final c in [appClaro, appEscuro]) {
          expect(contraste(c.titulo, c.fundo),
              greaterThanOrEqualTo(4.5),
              reason: '$paleta título oposto');
          expect(contraste(c.texto, c.fundo),
              greaterThanOrEqualTo(4.5),
              reason: '$paleta texto oposto');
        }
      }
    });

    test('troca automática claro/escuro pelo relógio', () {
      // Mesma regra do Java (temaEscuroVigente): 06h-18h claro.
      expect(temaAutomaticoParaHora(5), ThemeMode.dark);
      expect(temaAutomaticoParaHora(6), ThemeMode.light);
      expect(temaAutomaticoParaHora(17), ThemeMode.light);
      expect(temaAutomaticoParaHora(18), ThemeMode.dark);
      // Virando o relógio, a oposta inverte junto.
      final dia = coresAnotadaOposta(
          'padrao', temaAutomaticoParaHora(12) == ThemeMode.dark);
      final noite = coresAnotadaOposta(
          'padrao', temaAutomaticoParaHora(22) == ThemeMode.dark);
      expect(luminancia(dia.fundo), lessThan(luminancia(noite.fundo)));
    });
  });

  group('heads-up por cima da Uber/99 (v47)', () {
    test('canal novo HIGH, sem full-screen intent nem overlay', () {
      final java = File(
              'android/app/src/main/kotlin/br/com/marcusaben/controle/'
              'NotificacoesLeitor.java')
          .readAsStringSync();
      expect(java, contains('corrida_anotada_heads_up'));
      expect(java, contains('IMPORTANCE_HIGH'));
      expect(java, contains('CATEGORY_STATUS'));
      expect(java, contains('PRIORITY_HIGH'));
      expect(java, contains('setTimeoutAfter(8000)'));
      expect(java, isNot(contains('setFullScreenIntent')));
      final manifest =
          File('android/app/src/main/AndroidManifest.xml')
              .readAsStringSync();
      // v84 bolinha opcional declara overlay; permissao so ao ligar.
      expect(manifest, contains('SYSTEM_ALERT_WINDOW'));
      expect(manifest, isNot(contains('USE_FULL_SCREEN_INTENT')));
    });
  });
}
