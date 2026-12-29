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
  });
}
