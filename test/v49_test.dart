import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/widgets/notificacao_estado.dart';

/// v49 (feedback do Marcus 25/12: "ficou mais poluído"):
/// persistente volta ao formato limpo padrão do Android —
/// sem caixa interna/RemoteViews, sem botão no corpo
/// duplicando a ação, sem logo grande, texto sem truncar,
/// UMA ação só. "Corrida anotada" mantém corpo customizado
/// em cor oposta ao tema, com texto encurtado pra caber.
void main() {
  final java = File(
          'android/app/src/main/kotlin/br/com/marcusaben/controle/'
          'NotificacoesLeitor.java')
      .readAsStringSync();

  group('persistente limpa (v49)', () {
    test('sem RemoteViews, sem large icon, uma ação só', () {
      final inicio = java.indexOf('static void mostrarPersistente');
      final fim = java.indexOf('static void cancelarPersistente');
      final trecho = java.substring(inicio, fim);
      expect(trecho, isNot(contains('new RemoteViews')));
      expect(trecho, isNot(contains('setCustomContentView')));
      expect(trecho, isNot(contains('setCustomBigContentView')));
      expect(trecho, isNot(contains('DecoratedCustomViewStyle')));
      expect('addAction'.allMatches(trecho), hasLength(1));
      expect(trecho, contains('"● Monitoramento ligado"'));
      expect(trecho, contains('"Desligar monitoramento"'));
      // 30/12/2026: desligado não posta persistente nenhuma —
      // sem título "desligado" e sem ação de religar na gaveta.
      expect(trecho, isNot(contains('"Monitoramento desligado"')));
      expect(trecho, isNot(contains('"Ligar monitoramento"')));
      expect(trecho, contains('cancelarTodasLeitor'));
      // Logo grande fora de todas as notificações.
      expect(java, isNot(contains('setLargeIcon')));
      // Layout e botões da caixa interna removidos.
      expect(
          File('android/app/src/main/res/layout/notificacao_estado.xml')
              .existsSync(),
          isFalse);
    });

    test('estado: símbolo, título e ação única por estado', () {
      final ligado =
          estadoPersistente(ligado: true, paleta: 'padrao', appEscuro: true);
      final desligado =
          estadoPersistente(ligado: false, paleta: 'padrao', appEscuro: true);
      expect(ligado.simbolo, '●');
      expect(desligado.simbolo, '○');
      expect(ligado.titulo, 'Monitoramento ligado');
      expect(desligado.titulo, 'Monitoramento desligado');
      expect(ligado.acao, 'Desligar monitoramento');
      expect(desligado.acao, 'Ligar monitoramento');
      // Daltonismo: azul ligado x laranja desligado.
      final dLigado = estadoPersistente(
          ligado: true, paleta: 'daltonismo', appEscuro: false);
      final dDesligado = estadoPersistente(
          ligado: false, paleta: 'daltonismo', appEscuro: false);
      expect(dLigado.corSimbolo, isNot(dDesligado.corSimbolo));
    });

    test('resumo curto cabe numa linha sem truncar', () {
      final agora = DateTime(2026, 12, 25, 9);
      expect(resumoLeitorCurto(const [], agora),
          'Esperando a próxima corrida.');
      final hoje = resumoLeitorCurto([
        for (var i = 0; i < 19; i++)
          Corrida(
              data: '2026-12-25',
              hora: '0${i % 10}:00',
              valor: 25,
              origem: 'Uber',
              automatica: true,
              status: 'fechada'),
      ], agora);
      expect(hoje, 'Hoje: 19 corridas • R\$ 475,00');
      expect(hoje.length, lessThanOrEqualTo(48));
      final ontem = resumoLeitorCurto([
        const Corrida(
            data: '2026-12-24',
            hora: '22:54',
            valor: 18,
            origem: 'Uber',
            automatica: true,
            status: 'fechada'),
      ], agora);
      // v50: linha da última ganhou valor (e km quando há).
      expect(ontem, 'Última: Uber 24/12 22:54 • R\$ 18,00');
      expect(ontem.length, lessThanOrEqualTo(48));
    });
  });

  group('Corrida anotada continua oposta, texto curto (v49)', () {
    test('corpo customizado só na anotada', () {
      expect('setCustomContentView'.allMatches(java), hasLength(1));
      expect(java, contains('corpoOposto'));
      expect(java, contains('R.layout.notificacao_anotada'));
    });

    test('texto sem repetir "anotada" e cabe no heads-up', () {
      final fechada = textoCorridaAnotada(const Corrida(
        data: '2026-12-25',
        hora: '08:00',
        valor: 18.5,
        origem: 'Uber',
        categoria: 'Comfort',
        automatica: true,
        status: 'fechada',
        kmDestino: 8,
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
        ufDestino: 'SP',
      ));
      expect(fechada, contains('R\$ 18,50'));
      expect(fechada, isNot(contains('anotada')));
      final andamento = textoCorridaAnotada(const Corrida(
        data: '2026-12-25',
        hora: '08:00',
        valor: 18.5,
        origem: '99',
        automatica: true,
        status: 'rascunho',
        kmDestino: 8,
      ));
      expect(andamento, endsWith('em andamento'));
      expect(andamento, isNot(contains('anotada')));
    });
  });
}
