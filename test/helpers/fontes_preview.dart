import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carrega as fontes distribuídas pelo SDK Flutter para previews golden.
///
/// O nome dos arquivos varia entre versões/plataformas do SDK
/// (Roboto-Regular.ttf ou roboto-regular.ttf). A busca é feita sem
/// diferenciar maiúsculas/minúsculas para não depender do filesystem.
Future<bool> carregarFontesPreview() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  final bases = <String>[
    '../tools/flutter/bin/cache/artifacts/material_fonts',
    if (flutterRoot != null && flutterRoot.isNotEmpty)
      '$flutterRoot/bin/cache/artifacts/material_fonts',
  ];

  for (final base in bases) {
    final diretorio = Directory(base);
    if (!diretorio.existsSync()) continue;

    final arquivos = <String, File>{};
    for (final entidade in diretorio.listSync(followLinks: false)) {
      if (entidade is File) {
        final nome = entidade.uri.pathSegments.last.toLowerCase();
        arquivos[nome] = entidade;
      }
    }

    final roboto = FontLoader('Roboto');
    var encontrouRoboto = false;
    for (final nome in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
    ]) {
      final arquivo = arquivos[nome];
      if (arquivo == null) continue;
      encontrouRoboto = true;
      roboto.addFont(arquivo.readAsBytes().then(ByteData.sublistView));
    }
    if (encontrouRoboto) await roboto.load();

    final icones = arquivos['materialicons-regular.otf'];
    if (icones != null) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(icones.readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }

    if (encontrouRoboto || icones != null) return true;
  }
  return false;
}

/// Golden só compara quando o PNG existe no repositório ou quando
/// o desenvolvedor pediu regeneração (--update-goldens). Sem PNG,
/// o teste ainda verifica que a tela monta sem exceção.
bool goldenComparavel(String caminho) {
  if (autoUpdateGoldenFiles) return true;
  final daRaiz = caminho.startsWith('../') ? caminho.substring(3) : caminho;
  return File(daRaiz).existsSync();
}
