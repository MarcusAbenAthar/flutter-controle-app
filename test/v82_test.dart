import 'dart:io';

import 'package:controle/screens/tela_conta.dart'
    show textoMonitoramentoMotorista;
import 'package:controle/services/changelog.dart';
import 'package:controle/services/detector_oferta.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v82 notificação bloqueada não é silêncio (Paulo)', () {
    test('lendo sem permissão: avisa, corrida continua anotada', () {
      final t = textoMonitoramentoMotorista(
        monitoramentoLigado: true,
        leituraAtiva: true,
        conectado: true,
        notificacaoPermitida: false,
      );
      expect(t, contains('ligado e lendo'));
      expect(t, contains('continua anotada'));
      expect(t, contains('não deixa'));
      expect(t, contains('Permitir notificação'));
      // Nunca o texto de sucesso puro nesse estado.
      expect(t, isNot(contains('estado de verdade é este')));
    });
    test('com permissão segue o texto de sucesso', () {
      expect(
        textoMonitoramentoMotorista(
          monitoramentoLigado: true,
          leituraAtiva: true,
          conectado: true,
          notificacaoPermitida: true,
        ),
        contains('ligado e lendo'),
      );
    });
    test('sem sinal vence falta de notificação (mais grave)', () {
      expect(
        textoMonitoramentoMotorista(
          monitoramentoLigado: true,
          leituraAtiva: true,
          conectado: false,
          notificacaoPermitida: false,
        ),
        contains('sem sinal'),
      );
    });
    test('desligado/sem leitura não falam de notificação', () {
      for (final t in [
        textoMonitoramentoMotorista(
          monitoramentoLigado: false,
          leituraAtiva: true,
          conectado: true,
          notificacaoPermitida: false,
        ),
        textoMonitoramentoMotorista(
          monitoramentoLigado: true,
          leituraAtiva: false,
          conectado: false,
          notificacaoPermitida: false,
        ),
      ]) {
        expect(t, isNot(contains('Permitir notificação')));
      }
    });
  });

  group('v82 fiação nativa/Dart (fonte)', () {
    final canal = File(
      'android/app/src/main/kotlin/br/com/marcusaben/controle/'
      'LeituraCorridaChannel.java',
    ).readAsStringSync();
    final notif = File(
      'android/app/src/main/kotlin/br/com/marcusaben/controle/'
      'NotificacoesLeitor.java',
    ).readAsStringSync();
    final conta = File('lib/screens/tela_conta.dart').readAsStringSync();
    final servico = File(
      'lib/services/leitura_servico.dart',
    ).readAsStringSync();

    test('permissaoNotificacao = podePostar no canal persistente', () {
      expect(canal, contains('NotificacoesLeitor.podePostar'));
      expect(canal, contains('CANAL_PERSISTENTE'));
      expect(canal, contains('"abrirConfigNotificacoes"'));
      expect(canal, contains('ACTION_APP_NOTIFICATION_SETTINGS'));
      expect(canal, contains('EXTRA_APP_PACKAGE'));
    });
    test('podePostar cobre grant + app + canal', () {
      expect(notif, contains('POST_NOTIFICATIONS'));
      expect(notif, contains('areNotificationsEnabled'));
      expect(notif, contains('IMPORTANCE_NONE'));
    });
    test('Conta: botão, alerta e recarga ao voltar', () {
      expect(conta, contains("Text('Permitir notificação')"));
      expect(conta, contains('_semNotificacao'));
      expect(conta, contains('abrirConfigNotificacoes()'));
      expect(conta, contains('didChangeAppLifecycleState'));
      expect(servico, contains('abrirConfigNotificacoes'));
    });
    test('auditoria v81: teto no stream e senha limpa', () {
      for (final f in [
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
            'AtualizacaoAutomatica.java',
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
            'AtualizacaoChannel.java',
      ]) {
        expect(File(f).readAsStringSync(), contains('tamanho-excedido'));
      }
      expect(conta, contains('senha.clear()'));
    });
  });

  group('v82 card Uber sem valor (16:40/16:55)', () {
    final servico =
        File(
          'android/app/src/main/kotlin/br/com/marcusaben/controle/'
          'CorridaAccessibilityService.java',
        ).readAsStringSync() +
        '\n' +
        File(
          'android/app/src/main/kotlin/br/com/marcusaben/controle/'
          'RegrasV3.java',
        ).readAsStringSync() +
        '\n' +
        File(
          'android/app/src/main/kotlin/br/com/marcusaben/controle/'
          'PortaoColetaV3.java',
        ).readAsStringSync();
    test('maiorValor exclui R\$ que o parser Dart descarta', () {
      for (final termo in [
        'ganhos do dia',
        'total do dia',
        'seus ganhos',
        'ultima viagem',
        'voce ganhou',
      ]) {
        expect(servico, contains('"$termo"'));
      }
    });
    test('portões pré-OCR registram motivo (prova na próxima)', () {
      expect(servico, contains('farejo-oferta-sem-fase-oferta'));
      expect(servico, contains('fase-oferta-sem-sinal-card')); // motor novo: farejo nao bloqueia coleta
      expect(servico, contains('registrarPortaoOferta'));
    });
  });

  group('v82 pré-OCR Uber (feedback id2)', () {
    const detector = DetectorOferta();
    test('throttle-sem-sinal-forte: aceitar genérico fura', () {
      expect(detector.farejar(['Aceitar Comfort']), Farejo.ofertaProvavel);
      expect(detector.farejar(['Aceitar • R\$ 32,50']), Farejo.ofertaProvavel);
      // Preferências continua fora.
      expect(detector.farejar(['Aceitar dinheiro']), Farejo.semFarejo);
    });
    test('throttle-sem-sinal-forte: valor+categoria fura', () {
      expect(detector.farejar(['Comfort', 'R\$ 32,50']), Farejo.ofertaProvavel);
      // Valor solto (total do dia) continua sem acordar.
      expect(detector.farejar(['R\$ 210,00']), Farejo.semFarejo);
      expect(detector.farejar(['Comfort']), Farejo.semFarejo);
    });
    test('teto-coletas e rechecagem são por pacote; '
        'arvore-vazia recheca; captura-preta repete', () {
      final servico =
          File(
            'android/app/src/main/kotlin/br/com/marcusaben/controle/'
            'CorridaAccessibilityService.java',
          ).readAsStringSync() +
          '\n' +
          File(
            'android/app/src/main/kotlin/br/com/marcusaben/controle/'
            'PortaoColetaV3.java',
          ).readAsStringSync();
      expect(servico, contains('"throttle-sem-sinal-forte"'));
      expect(servico, contains('"teto-de-coletas"'));
      expect(servico, contains('"arvore-vazia"'));
      expect(servico, contains('Map<String, Integer> coletasNaJanela'));
      expect(servico, contains('Set<String> rechecagemPendente'));
      expect(servico, contains('if (event != null) agendarRechecagem(pacote)'));
      // Segunda foto na captura-preta (tentativa 2).
      expect(
        'captura-preta-valor-pendente'.allMatches(servico).length,
        greaterThanOrEqualTo(2),
      );
      expect(servico, contains('tentativa == 1'));
    });
  });

  test('changelog v82 presente', () {
    final e = historicoChangelog.where((e) => e.codigo == 82).single;
    expect(e.nome, '1.76.0');
  });
}
