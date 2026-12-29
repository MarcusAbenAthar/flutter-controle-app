import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bolinha recupera coordenadas fora da tela na abertura e rotação', () {
    final java = File(
      'android/app/src/main/kotlin/br/com/marcusaben/controle/'
      'BolinhaService.java',
    ).readAsStringSync();

    expect(java, contains('getDefaultDisplay().getRealSize(tela)'));
    expect(java, contains('int maxX = Math.max(0, tela.x - params.width - margem)'));
    expect(java, contains('int maxY = Math.max(0, tela.y - params.height - rodape)'));
    expect(java, contains('Math.min(params.x, maxX)'));
    expect(java, contains('Math.min(params.y, maxY)'));
    expect(java, contains('ajustarPosicao(true)'));
    expect(java, contains('onConfigurationChanged('));
    expect(java, contains('ajustarPosicao(false)'));
    expect(java, contains('putInt("bolinha_x", x)'));
    expect(java, contains('putInt("bolinha_y", y)'));
  });

  test('recuperação mantém bolinha opcional e não liga serviço sozinha', () {
    final java = File(
      'android/app/src/main/kotlin/br/com/marcusaben/controle/'
      'BolinhaService.java',
    ).readAsStringSync();
    final dart = File('lib/services/bolinha.dart').readAsStringSync();

    expect(java, contains('if (!temPermissao(this))'));
    expect(dart, contains('if (ligada && await temPermissao())'));
    expect(dart, contains('await esconder()'));
  });
}
