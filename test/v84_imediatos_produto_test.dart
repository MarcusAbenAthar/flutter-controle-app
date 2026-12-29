import 'dart:io';

import 'package:controle/screens/tela_conta.dart'
    show
        avisoSemaforoSemLeitura,
        rotuloCustoSemaforo,
        textoDepuradorPrivacidade,
        textoSemaforoConta;
import 'package:controle/services/leitura_corrida.dart'
    show EstadoLeitor, leituraHomeDe;
import 'package:flutter_test/flutter_test.dart';

/// v84 (auditoria, Imediatos de produto): texto da Conta
/// alinhado ao código, sem promessa falsa.
void main() {
  group('depurador: retenção real e interruptor invisível', () {
    test('texto diz 900 telas / 144h, nunca 100 / 48h', () {
      for (final visivel in [true, false]) {
        final t = textoDepuradorPrivacidade(interruptorVisivel: visivel);
        expect(t, contains('900'));
        expect(t, contains('144 horas'));
        expect(t, isNot(contains('48')));
        expect(t, isNot(contains('será desligado')));
      }
    });

    test('nível <3 não recebe promessa de desligar na Conta', () {
      final t = textoDepuradorPrivacidade(interruptorVisivel: false);
      expect(t, isNot(contains('logo abaixo')));
      expect(t, isNot(contains('Você pode desligar')));
      // O caminho real de quem não vê o interruptor.
      expect(t, contains('monitoramento desligado'));
    });

    test('nível 3 vê onde desliga e apaga', () {
      final t = textoDepuradorPrivacidade(interruptorVisivel: true);
      expect(t, contains('desligar e apagar'));
      expect(t, contains('Depurador de tela'));
    });

    test('Conta não promete mais 100/48h em nenhum texto', () {
      final conta = File('lib/screens/tela_conta.dart').readAsStringSync();
      expect(conta, isNot(contains('máx. 100')));
      expect(conta, isNot(contains('48h')));
      expect(conta, isNot(contains('48 horas')));
      expect(conta, contains('máx. 900'));
    });
  });

  group('semáforo: onde aparece, escopo e aviso sem leitura', () {
    test('bolinha ligada e liberada: sinal na bolinha', () {
      final t = textoSemaforoConta(
        bolinhaLigada: true,
        bolinhaPermitida: true,
        temConfigSalva: true,
      );
      expect(t, contains('pinta a bolinha na tela'));
      expect(t, contains('Agora o sinal aparece na bolinha'));
      expect(t, contains('notificação silenciosa na gaveta'));
    });

    test('sem bolinha: sinal na gaveta', () {
      final t = textoSemaforoConta(
        bolinhaLigada: false,
        bolinhaPermitida: false,
        temConfigSalva: true,
      );
      expect(t, contains('Agora o sinal aparece na gaveta'));
    });

    test('só oferta exclusiva, 8 segundos', () {
      final t = textoSemaforoConta(
        bolinhaLigada: false,
        bolinhaPermitida: false,
        temConfigSalva: true,
      );
      expect(t, contains('oferta exclusiva'));
      expect(t, contains('Radar'));
      expect(t, contains('lista de corridas'));
      expect(t, contains('agendada não recebem sinal'));
      expect(t, contains('8 segundos'));
    });

    test('ligado sem monitoramento/leitura avisa; senão, silêncio', () {
      expect(
        avisoSemaforoSemLeitura(
          semaforoLigado: true,
          monitoramentoLigado: false,
          leituraAtiva: true,
        ),
        contains('monitoramento está desligado'),
      );
      expect(
        avisoSemaforoSemLeitura(
          semaforoLigado: true,
          monitoramentoLigado: true,
          leituraAtiva: false,
        ),
        contains('leitura está desligada no Android'),
      );
      expect(
        avisoSemaforoSemLeitura(
          semaforoLigado: true,
          monitoramentoLigado: true,
          leituraAtiva: true,
        ),
        isNull,
      );
      expect(
        avisoSemaforoSemLeitura(
          semaforoLigado: false,
          monitoramentoLigado: false,
          leituraAtiva: false,
        ),
        isNull,
      );
    });

    test('sinal velho: 8s na bolinha e na notificação', () {
      final bolinha = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'BolinhaService.java',
      ).readAsStringSync();
      expect(bolinha, contains('SINAL_VISIVEL_MS = 8_000'));
      final semaforo = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'SemaforoBolinha.java',
      ).readAsStringSync();
      expect(semaforo, contains('setTimeoutAfter(8_000)'));
      expect(semaforo, isNot(contains('20_000')));
    });
  });

  group('custo de exemplo sem config', () {
    test('sem config é exemplo rotulado, nunca "seu custo"', () {
      final r = rotuloCustoSemaforo(
        temConfigSalva: false,
        custoFormatado: 'R\$ 0,99',
      );
      expect(r, contains('custo de exemplo'));
      expect(r, contains('não é o custo do seu carro'));
      expect(r, isNot(contains('seu custo')));
      final t = textoSemaforoConta(
        bolinhaLigada: false,
        bolinhaPermitida: false,
        temConfigSalva: false,
      );
      expect(t, isNot(contains('seu custo')));
    });

    test('com config é o custo dele', () {
      expect(
        rotuloCustoSemaforo(temConfigSalva: true, custoFormatado: 'R\$ 0,99'),
        'seu custo de R\$ 0,99/km',
      );
    });
  });

  test('popup: passo da configuração restrita usa "Controle"', () {
    final g = leituraHomeDe(
      const EstadoLeitor(servicoAtivo: false, monitoramentoLigado: true),
      DateTime(2026, 12, 29, 6),
    );
    final passos = g.passos.join(' ');
    expect(passos, contains('Configurações > Apps > Controle,'));
    expect(passos, isNot(contains('Apps > Controle Diário')));
    // O nome do app no Android é "Controle" (AndroidManifest).
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:label="Controle"'));
  });
}
