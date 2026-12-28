import 'package:controle/services/conta.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mensagens de erro da conta', () {
    test('e-mail/senha não ativado no console orienta o Marcus', () {
      expect(mensagemErroConta('operation-not-allowed'),
          contains('console do Firebase'));
    });
    test('credencial errada e e-mail em uso', () {
      expect(mensagemErroConta('invalid-credential'), contains('incorretos'));
      expect(
          mensagemErroConta('credential-already-in-use'), contains('Entrar'));
      expect(mensagemErroConta('weak-password'), contains('6 caracteres'));
    });
  });

}
