import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fontes reais para os previews golden, quando disponíveis.
///
/// No ambiente local do Marcus o Flutter fica em `../tools/flutter`;
/// no CI o SDK vem de outro caminho (FLUTTER_ROOT). Sem a fonte, o
/// preview ainda monta a tela — só não compara pixel, porque a
/// renderização sem Roboto não é comparável ao golden gerado local.
Future<bool> carregarFontesPreview() async {
  final bases = <String>[
    '../tools/flutter/bin/cache/artifacts/material_fonts',
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
  ];
  for (final base in bases) {
    final regular = File('$base/Roboto-Regular.ttf');
    if (!regular.existsSync()) continue;
    Future<ByteData> bytes(String nome) =>
        File('$base/$nome').readAsBytes().then(ByteData.sublistView);
    final roboto = FontLoader('Roboto')
      ..addFont(bytes('Roboto-Regular.ttf'))
      ..addFont(bytes('Roboto-Medium.ttf'))
      ..addFont(bytes('Roboto-Bold.ttf'));
    await roboto.load();
    final icones = File('$base/MaterialIcons-Regular.otf');
    if (icones.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(bytes('MaterialIcons-Regular.otf'));
      await loader.load();
    }
    return true;
  }
  return false;
}

/// Golden só compara quando o PNG existe no repositório ou quando
/// o desenvolvedor pediu regeneração (`--update-goldens`). Os PNGs
/// de preview vivem fora do repo temporário de auditoria; sem eles,
/// o teste continua provando que a tela monta sem exceção.
bool goldenComparavel(String caminho) {
  if (autoUpdateGoldenFiles) return true;
  // matchesGoldenFile resolve relativo ao arquivo de teste
  // (test/../previews-vNN = previews-vNN na raiz do projeto);
  // File resolve relativo ao diretório de trabalho (raiz).
  final daRaiz = caminho.startsWith('../') ? caminho.substring(3) : caminho;
  return File(daRaiz).existsSync();
}
