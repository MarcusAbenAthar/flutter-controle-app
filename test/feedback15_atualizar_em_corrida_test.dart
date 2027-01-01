import 'package:controle/services/atualizacao.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('feedback 15: estado em-corrida preso não bloqueia '
      'comando manual de atualizar', () {
    expect(
      comandoAtualizarManualLiberado(corridaAberta: true),
      isTrue,
    );
    expect(
      comandoAtualizarManualLiberado(corridaAberta: false),
      isTrue,
    );
  });

  test('notificação automática de pronta continua esperando '
      'a corrida fechar', () {
    expect(
      deveNotificarPronta(
        chaveLigada: true,
        prontaCodigo: 93,
        codigoInstalado: 92,
        corridaAberta: true,
      ),
      isFalse,
    );
    expect(
      deveNotificarPronta(
        chaveLigada: true,
        prontaCodigo: 93,
        codigoInstalado: 92,
        corridaAberta: false,
      ),
      isTrue,
    );
  });
}
