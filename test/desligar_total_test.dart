import 'dart:io';

import 'package:controle/screens/tela_conta.dart'
    show textoMonitoramentoMotorista;
import 'package:flutter_test/flutter_test.dart';

/// 30/12/2026: desligar de verdade — sem leitura, sem
/// notificação (nem persistente "desligado"), app quieto,
/// sem revogar a acessibilidade. Religar restaura
/// persistente e preferências (bolinha/semáforo intactas).
///
/// Sem aparelho/emulador aqui: o contrato nativo é conferido
/// na fonte (mesmo estilo de v49/v82), e o texto da Conta é
/// função pura. Prova em aparelho continua pendente.
void main() {
  String java(String nome) => File(
    'android/app/src/main/kotlin/br/com/marcusaben/controle/$nome',
  ).readAsStringSync();

  final notificacoes = java('NotificacoesLeitor.java');
  final servico = java('CorridaAccessibilityService.java');
  final vigia = java('LeitorWatchdogJobService.java');
  final receiver = java('MonitoramentoReceiver.java');
  final canal = java('LeituraCorridaChannel.java');
  final bolinha = java('BolinhaService.java');
  final bolinhaCanal = java('BolinhaChannel.java');
  final semaforo = java('SemaforoBolinha.java');
  final despertar = java('DespertarTelaReceiver.java');

  String trecho(String fonte, String inicio, String fim) {
    final i = fonte.indexOf(inicio);
    expect(i, greaterThanOrEqualTo(0), reason: inicio);
    final j = fonte.indexOf(fim, i);
    expect(j, greaterThan(i), reason: fim);
    return fonte.substring(i, j);
  }

  group('desligado não posta nada (portas de notificação)', () {
    test('persistente: desligado cancela tudo, nunca posta', () {
      final t = trecho(
        notificacoes,
        'static void mostrarPersistente',
        'private static String paleta',
      );
      expect(t, contains('monitoramentoLigado'));
      expect(t, contains('cancelarTodasLeitor'));
      expect(t, contains('BolinhaService.esconder'));
      expect(t, isNot(contains('"Monitoramento desligado"')));
      expect(t, isNot(contains('"Ligar monitoramento"')));
      // Portão antes de qualquer notify.
      expect(
        t.indexOf('cancelarTodasLeitor'),
        lessThan(t.indexOf('nm.notify')),
      );
    });

    test('cancelarTodasLeitor cobre as quatro notificações', () {
      final t = trecho(
        notificacoes,
        'static void cancelarTodasLeitor',
        'static void mostrarSemSinal',
      );
      expect(t, contains('cancelarPersistente'));
      expect(t, contains('cancelarAnotada'));
      expect(t, contains('cancelarSemSinal'));
      expect(t, contains('SemaforoBolinha.cancelar'));
    });

    test('anotada e sem-sinal respeitam o portão', () {
      final anotada = trecho(
        notificacoes,
        'static boolean mostrarAnotada',
        'criarCanais(ctx);',
      );
      expect(anotada, contains('monitoramentoLigado'));
      expect(anotada, contains('cancelarAnotada'));
      expect(anotada, contains('return false'));

      final semSinal = trecho(
        notificacoes,
        'static void mostrarSemSinal',
        'criarCanais(ctx);',
      );
      expect(semSinal, contains('monitoramentoLigado'));
      expect(semSinal, contains('cancelarTodasLeitor'));
    });

    test('semáforo: sem sinal desligado, preferência intacta', () {
      expect(semaforo, contains('static void cancelar'));
      final t = trecho(semaforo, 'public static void aoVerCard', 'K_SEMAFORO');
      expect(t, contains('monitoramentoLigado'));
      // Nunca apaga a preferência do semáforo ao desligar.
      expect(semaforo, isNot(contains('remove(K_SEMAFORO)')));
      expect(semaforo, isNot(contains('putString(K_SEMAFORO')));
    });
  });

  group('dono único do estado', () {
    test('definirMonitoramento aplica o estado inteiro', () {
      final t = trecho(
        servico,
        'static void aplicarEstadoMonitoramento',
        'static void sincronizarPadroes',
      );
      // Desligado: limpa gaveta, bolinha, despertar e vigia.
      expect(t, contains('cancelarTodasLeitor'));
      expect(t, contains('BolinhaService.esconder'));
      expect(t, contains('DespertarTelaReceiver.cancelar'));
      expect(t, contains('cancelarJobs'));
      // Religado: vigia + persistente + bolinha pela
      // preferência guardada, sem conceder nada de novo.
      expect(t, contains('agendarPeriodico'));
      expect(t, contains('mostrarPersistente'));
      expect(t, contains('preferenciaLigada'));
      expect(t, contains('BolinhaService.mostrar'));
      // Nunca revoga acessibilidade nem mexe nas preferências
      // de bolinha/semáforo.
      expect(t, isNot(contains('disableSelf')));
      expect(t, isNot(contains('bolinha_flutuante_v84", "0"')));
      expect(t, isNot(contains('semaforo_corrida_v84')));
    });

    test('leitura continua somente leitura e portão na 1ª linha', () {
      final t = trecho(
        servico,
        'public void onAccessibilityEvent',
        'carregarContadores();',
      );
      expect(t, contains('if (!monitoramentoLigado(this)) return;'));
      // Assíncrono que pousa depois do desligar não anota.
      expect(
        trecho(servico, 'private void enfileirar(', 'TRAVA_FILA'),
        contains('monitoramentoLigado'),
      );
      expect(
        trecho(servico, 'private void capturarCard(', 'pacotePrimeiroPlano'),
        contains('monitoramentoLigado'),
      );
    });

    test('serviço conectado desligado fica quieto', () {
      final t = trecho(
        servico,
        'protected void onServiceConnected',
        'private void marcarDesconectado',
      );
      expect(t, contains('cancelarTodasLeitor'));
      expect(t, contains('cancelarJobs'));
    });
  });

  group('vigia, receiver, canal e despertar respeitam', () {
    test('vigia: portão antes de recuperar/alertar/republicar', () {
      final t = trecho(
        vigia,
        'static boolean verificarAgora',
        'tentarRecuperar',
      );
      expect(t, contains('monitoramentoLigado'));
      expect(t, contains('cancelarTodasLeitor'));
      expect(t, contains('cancelarJobs'));
      expect(vigia, contains('static void cancelarJobs'));
      // Agendar desligado cancela em vez de armar.
      expect(
        trecho(vigia, 'static void agendarPeriodico', 'JobInfo job'),
        contains('cancelarJobs'),
      );
      expect(
        trecho(vigia, 'static void agendarVerificacao', 'JobInfo job'),
        contains('cancelarJobs'),
      );
    });

    test('receiver e canal não republicam desligado', () {
      expect(receiver, contains('definirMonitoramento'));
      expect(receiver, contains('mostrarPersistente'));
      expect(canal, contains('cancelarTodasLeitor'));
      expect(canal, contains('monitoramentoDefinir'));
    });

    test('despertar de tela não acende desligado', () {
      expect(
        trecho(despertar, 'static void agendar', 'AlarmManager am'),
        contains('monitoramentoLigado'),
      );
      expect(
        trecho(despertar, 'public void onReceive', 'EXTRA_APP'),
        contains('monitoramentoLigado'),
      );
    });
  });

  group('bolinha some desligado e volta religado', () {
    test('mostrar/sinal/start respeitam o portão', () {
      expect(
        trecho(bolinha, 'static void mostrar(', 'temPermissao(ctx)) return'),
        contains('monitoramentoLigado'),
      );
      expect(
        trecho(
          bolinha,
          'static void mostrarSinal',
          'temPermissao(ctx)) return',
        ),
        contains('monitoramentoLigado'),
      );
      expect(
        trecho(bolinha, 'public int onStartCommand', 'criarBolinha'),
        contains('START_NOT_STICKY'),
      );
      expect(bolinhaCanal, contains('monitoramentoLigado'));
    });

    test('Dart sincroniza sem mostrar desligado', () {
      final dart = File('lib/services/bolinha.dart').readAsStringSync();
      expect(dart, contains('monitoramentoLigado()'));
      expect(dart, contains('await esconder()'));
    });
  });

  group('Conta em linguagem de motorista (padrão Paulo)', () {
    test('desligado diz silêncio total e um passo óbvio', () {
      final t = textoMonitoramentoMotorista(
        monitoramentoLigado: false,
        leituraAtiva: true,
        conectado: true,
      );
      expect(t, contains('nenhuma tela é lida'));
      expect(t, contains('nenhuma notificação aparece'));
      expect(t, contains('bolinha some'));
      expect(t, contains('continua concedida'));
      expect(t, contains('religue no interruptor'));
      expect(t, contains('sem conceder nada de novo'));
    });

    test('ligado segue dizendo que lê e anota sozinho', () {
      final t = textoMonitoramentoMotorista(
        monitoramentoLigado: true,
        leituraAtiva: true,
        conectado: true,
      );
      expect(t, contains('ligado e lendo'));
    });
  });
}
