import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Retângulo de pixels que deve permanecer idêntico ao golden.
///
/// Use coordenadas da imagem final (após devicePixelRatio). Regiões
/// financeiras, identificadores e textos críticos devem ser protegidos
/// explicitamente; elas não recebem tolerância de intensidade nem de área.
class GoldenStrictRegion {
  const GoldenStrictRegion({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.label,
  }) : assert(width > 0),
       assert(height > 0);

  final int left;
  final int top;
  final int width;
  final int height;
  final String label;
}

/// Comparador experimental e isolado. O comparador estrito padrão do
/// Flutter permanece disponível e deve continuar sendo usado por padrão.
///
/// Política inicial (calibração necessária antes de ampliar o uso):
/// - delta máximo tolerado: 8 níveis por canal RGB (0–255);
/// - extensão máxima: 1% dos pixels pode exceder esse delta;
/// - regiões críticas configuradas são comparadas exatamente (delta 0).
class TolerantLocalFileComparator extends LocalFileComparator {
  TolerantLocalFileComparator(
    super.testFile, {
    this.maxChannelDelta = 8,
    this.maxDifferentPixelRatio = 0.01,
    this.strictRegions = const [],
  }) : assert(maxChannelDelta >= 0 && maxChannelDelta <= 255),
       assert(maxDifferentPixelRatio >= 0 && maxDifferentPixelRatio <= 1);

  final int maxChannelDelta;
  final double maxDifferentPixelRatio;
  final List<GoldenStrictRegion> strictRegions;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final goldenFile = File(golden.toFilePath());
    if (!await goldenFile.exists()) {
      throw TestFailure('Golden não encontrado: ${golden.toFilePath()}');
    }

    final actual = await _decode(imageBytes);
    final expected = await _decode(await goldenFile.readAsBytes());
    try {
      if (actual.width != expected.width ||
          actual.height != expected.height) {
        return false;
      }

      final actualData = await actual.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      final expectedData = await expected.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (actualData == null || expectedData == null) return false;

      final a = actualData.buffer.asUint8List(
        actualData.offsetInBytes,
        actualData.lengthInBytes,
      );
      final e = expectedData.buffer.asUint8List(
        expectedData.offsetInBytes,
        expectedData.lengthInBytes,
      );
      final width = actual.width;
      final height = actual.height;

      for (final region in strictRegions) {
        if (region.left < 0 ||
            region.top < 0 ||
            region.left + region.width > width ||
            region.top + region.height > height) {
          throw TestFailure(
            'Região crítica "${region.label}" fora da imagem '
            '(${width}x$height): '
            'left=${region.left}, top=${region.top}, '
            'width=${region.width}, height=${region.height}.',
          );
        }
        for (var y = region.top; y < region.top + region.height; y++) {
          for (var x = region.left; x < region.left + region.width; x++) {
            final offset = (y * width + x) * 4;
            for (var channel = 0; channel < 4; channel++) {
              if (a[offset + channel] != e[offset + channel]) {
                return false;
              }
            }
          }
        }
      }

      var differentPixels = 0;
      final totalPixels = width * height;
      for (var pixel = 0; pixel < totalPixels; pixel++) {
        final offset = pixel * 4;
        var exceedsDelta = false;
        for (var channel = 0; channel < 3; channel++) {
          if ((a[offset + channel] - e[offset + channel]).abs() >
              maxChannelDelta) {
            exceedsDelta = true;
            break;
          }
        }
        if (exceedsDelta) differentPixels++;
      }

      return differentPixels / totalPixels <= maxDifferentPixelRatio;
    } finally {
      actual.dispose();
      expected.dispose();
    }
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }
}
