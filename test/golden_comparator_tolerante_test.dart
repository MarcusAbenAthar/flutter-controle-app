import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'helpers/golden_comparator_tolerante.dart';

Future<Uint8List> _png({
  required int width,
  required int height,
  required void Function(ui.Canvas canvas) desenhar,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  desenhar(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
  } finally {
    image.dispose();
    picture.dispose();
  }
}

Future<void> _comparar({
  required Uint8List atual,
  required Uint8List esperado,
  required List<GoldenStrictRegion> regioes,
  required bool resultadoEsperado,
}) async {
  final directory = await Directory.systemTemp.createTemp(
    'golden-tolerance-calibration-',
  );
  final testFile = File('${directory.path}/calibration_test.dart');
  final goldenFile = File('${directory.path}/expected.png');
  try {
    await testFile.writeAsString('// synthetic comparator test');
    await goldenFile.writeAsBytes(esperado);
    final comparator = TolerantLocalFileComparator(
      testFile.uri,
      strictRegions: regioes,
    );
    expect(
      await comparator.compare(atual, goldenFile.uri),
      resultadoEsperado,
    );
  } finally {
    await directory.delete(recursive: true);
  }
}

void main() {
  const width = 100;
  const height = 100;
  final branco = ui.Paint()..color = const ui.Color(0xFFFFFFFF);
  final preto = ui.Paint()..color = const ui.Color(0xFF000000);
  final cinzaSuave = ui.Paint()..color = const ui.Color(0xFFF8F8F8);

  test('aceita variação RGB de até 8 níveis por canal', () async {
    final expected = await _png(
      width: width,
      height: height,
      desenhar: (canvas) => canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        branco,
      ),
    );
    final actual = await _png(
      width: width,
      height: height,
      desenhar: (canvas) => canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        cinzaSuave,
      ),
    );
    await _comparar(
      atual: actual,
      esperado: expected,
      regioes: const [],
      resultadoEsperado: true,
    );
  });

  test('reprova extensão acima de 1%, mesmo em região pequena', () async {
    final expected = await _png(
      width: width,
      height: height,
      desenhar: (canvas) => canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        branco,
      ),
    );
    final actual = await _png(
      width: width,
      height: height,
      desenhar: (canvas) {
        canvas.drawRect(
          const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          branco,
        );
        canvas.drawRect(
          const ui.Rect.fromLTWH(0, 0, 11, 11),
          preto,
        );
      },
    );
    await _comparar(
      atual: actual,
      esperado: expected,
      regioes: const [],
      resultadoEsperado: false,
    );
  });

  test('reprova perda localizada de valor financeiro em região crítica',
      () async {
    final expected = await _png(
      width: width,
      height: height,
      desenhar: (canvas) {
        canvas.drawRect(
          const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          branco,
        );
        // Bloco sintético representa a área ocupada pelo valor financeiro.
        canvas.drawRect(
          const ui.Rect.fromLTWH(40, 40, 8, 4),
          preto,
        );
      },
    );
    final actual = await _png(
      width: width,
      height: height,
      desenhar: (canvas) => canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        branco,
      ),
    );
    await _comparar(
      atual: actual,
      esperado: expected,
      regioes: const [
        GoldenStrictRegion(
          left: 38,
          top: 38,
          width: 12,
          height: 8,
          label: 'valor financeiro sintético',
        ),
      ],
      resultadoEsperado: false,
    );
  });

  test('reprova dimensões diferentes', () async {
    final expected = await _png(
      width: width,
      height: height,
      desenhar: (canvas) => canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        branco,
      ),
    );
    final actual = await _png(
      width: width - 1,
      height: height,
      desenhar: (canvas) => canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, (width - 1).toDouble(), height.toDouble()),
        branco,
      ),
    );
    await _comparar(
      atual: actual,
      esperado: expected,
      regioes: const [],
      resultadoEsperado: false,
    );
  });
}
