import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'dart:ui' as ui;

/// Região que exige igualdade RGBA exata (por exemplo, valores financeiros).
class GoldenProtectedRegion {
  const GoldenProtectedRegion(this.rect);

  final ui.Rect rect;
}

/// Resultado auditável da comparação tolerante de dois PNGs.
class GoldenToleranceResult {
  const GoldenToleranceResult({
    required this.matches,
    required this.changedPixelRatio,
    required this.changedPixels,
    required this.comparedPixels,
    required this.reason,
  });

  final bool matches;
  final double changedPixelRatio;
  final int changedPixels;
  final int comparedPixels;
  final String reason;
}

/// Compara PNGs sem alterar nem substituir o GoldenFileComparator do Flutter.
///
/// Regras independentes:
/// - RGB: diferenças de até [maxChannelDelta] por canal são toleradas;
/// - extensão: no máximo [maxChangedPixelRatio] dos pixels desprotegidos
///   podem exceder o limite RGB;
/// - regiões protegidas: igualdade RGBA exata, sem tolerância.
///
/// O canal alpha é sempre exato. Dimensões diferentes reprovam imediatamente.
Future<GoldenToleranceResult> compareGoldenPngBytes(
  Uint8List actualBytes,
  Uint8List expectedBytes, {
  int maxChannelDelta = 8,
  double maxChangedPixelRatio = 0.01,
  List<GoldenProtectedRegion> protectedRegions = const [],
}) async {
  if (maxChannelDelta < 0 || maxChannelDelta > 255) {
    throw ArgumentError.value(maxChannelDelta, 'maxChannelDelta');
  }
  if (maxChangedPixelRatio < 0 || maxChangedPixelRatio > 1) {
    throw ArgumentError.value(
      maxChangedPixelRatio,
      'maxChangedPixelRatio',
    );
  }

  final actual = await _decode(actualBytes);
  final expected = await _decode(expectedBytes);
  try {
    if (actual.width != expected.width ||
        actual.height != expected.height) {
      return GoldenToleranceResult(
        matches: false,
        changedPixelRatio: 1,
        changedPixels: actual.width * actual.height,
        comparedPixels: actual.width * actual.height,
        reason: 'Dimensões diferentes: '
            '${actual.width}x${actual.height} versus '
            '${expected.width}x${expected.height}.',
      );
    }

    final actualData = await actual.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    final expectedData = await expected.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    if (actualData == null || expectedData == null) {
      throw StateError('Não foi possível ler os pixels RGBA dos PNGs.');
    }

    final width = actual.width;
    final height = actual.height;
    var changedPixels = 0;
    var comparedPixels = 0;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final offset = (y * width + x) * 4;
        final dr = (actualData.getUint8(offset) -
                expectedData.getUint8(offset))
            .abs();
        final dg = (actualData.getUint8(offset + 1) -
                expectedData.getUint8(offset + 1))
            .abs();
        final db = (actualData.getUint8(offset + 2) -
                expectedData.getUint8(offset + 2))
            .abs();
        final da = (actualData.getUint8(offset + 3) -
                expectedData.getUint8(offset + 3))
            .abs();

        final protegido = protectedRegions.any(
          (region) => region.rect.contains(
            ui.Offset(x + 0.5, y + 0.5),
          ),
        );

        if (protegido) {
          if (dr != 0 || dg != 0 || db != 0 || da != 0) {
            final total = width * height;
            return GoldenToleranceResult(
              matches: false,
              changedPixelRatio: changedPixels / total,
              changedPixels: changedPixels,
              comparedPixels: comparedPixels,
              reason: 'Divergência em região protegida no pixel ($x, $y).',
            );
          }
          continue;
        }

        comparedPixels++;
        if (dr > maxChannelDelta ||
            dg > maxChannelDelta ||
            db > maxChannelDelta ||
            da != 0) {
          changedPixels++;
        }
      }
    }

    final ratio = comparedPixels == 0
        ? 0.0
        : changedPixels / comparedPixels;
    final matches = ratio <= maxChangedPixelRatio;
    return GoldenToleranceResult(
      matches: matches,
      changedPixelRatio: ratio,
      changedPixels: changedPixels,
      comparedPixels: comparedPixels,
      reason: matches
          ? 'Dentro dos limites configurados.'
          : 'Pixels divergentes: '
              '${(ratio * 100).toStringAsFixed(3)}% > '
              '${(maxChangedPixelRatio * 100).toStringAsFixed(3)}%.',
    );
  } finally {
    actual.dispose();
    expected.dispose();
  }
}

Future<ui.Image> _decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}


/// Adaptador opt-in para usar a política tolerante em um teste Golden.
/// O comparador padrão do Flutter permanece inalterado fora do escopo em que
/// este adaptador é atribuído a [goldenFileComparator].
class GoldenToleranceLocalFileComparator extends LocalFileComparator {
  GoldenToleranceLocalFileComparator(
    super.testFile, {
    this.protectedRegions = const [],
    this.maxChannelDelta = 8,
    this.maxChangedPixelRatio = 0.01,
  });

  final List<GoldenProtectedRegion> protectedRegions;
  final int maxChannelDelta;
  final double maxChangedPixelRatio;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final expectedFile = File.fromUri(Uri.base.resolve('test/').resolveUri(golden));
    if (!await expectedFile.exists()) {
      // Diagnóstico de resolução do Golden no CI antes do fallback padrão.
      // ignore: avoid_print
      print(
        'GoldenToleranceLocalFileComparator: arquivo esperado ausente: '
        '${expectedFile.path} (key=$golden).',
      );
      return super.compare(imageBytes, golden);
    }
    final result = await compareGoldenPngBytes(
      imageBytes,
      await expectedFile.readAsBytes(),
      maxChannelDelta: maxChannelDelta,
      maxChangedPixelRatio: maxChangedPixelRatio,
      protectedRegions: protectedRegions,
    );
    if (!result.matches) {
      // Preserva a imagem atual para auditoria visual do Golden que falhou.
      final failuresDir = Directory('test/failures');
      if (!await failuresDir.exists()) {
        await failuresDir.create(recursive: true);
      }
      final nomeGolden = golden.pathSegments.last.replaceFirst('.png', '');
      await File('${failuresDir.path}/${nomeGolden}_actual.png')
          .writeAsBytes(imageBytes, flush: true);
      // Diagnóstico explícito no log do CI; não altera limites nem Goldens.
      // ignore: avoid_print
      print(
        'GoldenToleranceLocalFileComparator: $golden: '
        '${result.reason} '
        '(pixels=${result.changedPixels}/${result.comparedPixels}, '
        'ratio=${(result.changedPixelRatio * 100).toStringAsFixed(4)}%).',
      );
      return false;
    }
    return true;
  }
}
