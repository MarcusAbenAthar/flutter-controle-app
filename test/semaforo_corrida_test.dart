import 'dart:io';

import 'package:controle/services/semaforo_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('semáforo de corrida', () {
    test('verde quando líquido por km atinge o limiar', () {
      final a = avaliarCorrida(valor: 30, km: 10, custoPorKm: 0.99);
      expect(a.semaforo, Semaforo.verde);
      expect(a.liquidoPorKm, closeTo(2.01, 0.001));
    });

    test('amarelo na faixa intermediária', () {
      final a = avaliarCorrida(valor: 25, km: 10, custoPorKm: 0.99);
      expect(a.semaforo, Semaforo.amarelo);
    });

    test('vermelho abaixo do amarelo', () {
      final a = avaliarCorrida(valor: 15, km: 10, custoPorKm: 0.99);
      expect(a.semaforo, Semaforo.vermelho);
    });

    test('sem valor ou km não inventa', () {
      expect(avaliarCorrida(valor: null, km: 10, custoPorKm: 1).semaforo,
          Semaforo.semDados);
      expect(avaliarCorrida(valor: 20, km: 0, custoPorKm: 1).semaforo,
          Semaforo.semDados);
    });

    test('limiares salvos são lidos; inválido volta ao padrão', () {
      final lidos = LimiaresSemaforo.deTexto('1.8|1.1');
      expect(lidos.verdeMinimoPorKm, 1.8);
      expect(lidos.amareloMinimoPorKm, 1.1);
      for (final invalido in [null, '', 'abc', '1.0|2.0', '2|0']) {
        final padrao = LimiaresSemaforo.deTexto(invalido);
        expect(padrao.verdeMinimoPorKm, 2.0);
        expect(padrao.amareloMinimoPorKm, 1.4);
      }
    });

    test('limiares configuráveis mudam o resultado', () {
      const limiares =
          LimiaresSemaforo(verdeMinimoPorKm: 1.0, amareloMinimoPorKm: 0.5);
      final a = avaliarCorrida(
          valor: 25, km: 10, custoPorKm: 0.99, limiares: limiares);
      expect(a.semaforo, Semaforo.verde);
    });

    test('não finito não inventa sinal (paridade com o Java)', () {
      for (final v in [double.nan, double.infinity]) {
        expect(avaliarCorrida(valor: v, km: 10, custoPorKm: 1).semaforo,
            Semaforo.semDados);
        expect(avaliarCorrida(valor: 30, km: v, custoPorKm: 1).semaforo,
            Semaforo.semDados);
        expect(avaliarCorrida(valor: 30, km: 10, custoPorKm: v).semaforo,
            Semaforo.semDados);
      }
      expect(
          const LimiaresSemaforo(
                  verdeMinimoPorKm: double.infinity,
                  amareloMinimoPorKm: 1)
              .valido,
          isFalse);
    });

    test('paridade Dart/Java: mesmos padrões e guardas', () {
      final java = File(
              'android/app/src/main/kotlin/br/com/marcusaben/controle/'
              'SemaforoBolinha.java')
          .readAsStringSync();
      const padrao = LimiaresSemaforo();
      expect(java, contains('double verde = ${padrao.verdeMinimoPorKm};'));
      expect(java, contains('double amarelo = ${padrao.amareloMinimoPorKm};'));
      expect(java, contains('Double.isFinite(valor)'));
      expect(java, contains('Double.isFinite(custoKm)'));
      // Mesma conta: líquido = valor/km - custo; verde >= limiar.
      expect(java, contains('valor / km - custoKm'));
      expect(java, contains('liquidoKm >= limiares[0]'));
    });

    test('sem bolinha usa aviso silencioso por 8 s com dedupe de 2 s', () {
      final java = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'SemaforoBolinha.java',
      ).readAsStringSync();
      final bolinha = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'BolinhaService.java',
      ).readAsStringSync();

      // Os dois recursos continuam opcionais e desligados por padrão.
      expect(java, contains('prefs.getString(K_SEMAFORO, "0")'));
      expect(java, contains('prefs.getString(K_BOLINHA, "0")'));
      // Sem bolinha ou sem permissão, só o sinal vai para a notificação.
      expect(
        java,
        contains('if (bolinhaLigada && BolinhaService.temPermissao(ctx))'),
      );
      expect(java, contains('notificar(ctx, sinal)'));
      expect(java, contains('setContentTitle(titulo)'));
      expect(java, isNot(contains('setContentText(')));

      // Dedupe monotônico de 2 s e janela visual de 8 s nos dois caminhos.
      expect(java, contains('SystemClock.elapsedRealtime()'));
      expect(java, contains('agora - ultimoEmMs < 2000'));
      expect(java, contains('b.setTimeoutAfter(8_000)'));
      expect(java, contains('HANDLER.postDelayed(EXPIRAR_NOTIFICACAO, 8_000)'));
      expect(java, contains('manager.cancel(ID_NOTIFICACAO)'));
      expect(bolinha, contains('SINAL_VISIVEL_MS = 8_000'));
    });
  });
}
