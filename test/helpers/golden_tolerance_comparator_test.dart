import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'golden_tolerance_comparator.dart';

Future<Uint8List> _png({
  required int width,
  required int height,
  required Map<ui.Offset, ui.Color> pixels,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..color = const ui.Color(0xFF202020);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    paint,
  );
  for (final entry in pixels.entries) {
    canvas.drawRect(
      ui.Rect.fromLTWH(entry.key.dx, entry.key.dy, 1, 1),
      ui.Paint()..color = entry.value,
    );
  }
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

void main() {
  test('aceita variação RGB dentro do limite de intensidade', () async {
    final expected = await _png(width: 10, height: 10, pixels: const {});
    final actual = await _png(
      width: 10,
      height: 10,
      pixels: const {ui.Offset(2, 2): ui.Color(0xFF252020)},
    );

    final result = await compareGoldenPngBytes(actual, expected);

    expect(result.matches, isTrue);
    expect(result.changedPixels, 0);
  });

  test('reprova quando a extensão excede 1%', () async {
    final expected = await _png(width: 10, height: 10, pixels: const {});
    final actual = await _png(
      width: 10,
      height: 10,
      pixels: const {
        ui.Offset(1, 1): ui.Color(0xFF404040),
        ui.Offset(2, 2): ui.Color(0xFF404040),
      },
    );

    final result = await compareGoldenPngBytes(actual, expected);

    expect(result.matches, isFalse);
    expect(result.changedPixels, 2);
    expect(result.changedPixelRatio, 0.02);
  });

  test('reprova alteração mínima em região financeira protegida', () async {
    final expected = await _png(width: 10, height: 10, pixels: const {});
    final actual = await _png(
      width: 10,
      height: 10,
      pixels: const {ui.Offset(5, 5): ui.Color(0xFF212020)},
    );

    final result = await compareGoldenPngBytes(
      actual,
      expected,
      protectedRegions: [
        GoldenProtectedRegion(
          const ui.Rect.fromLTWH(5, 5, 1, 1),
        ),
      ],
    );

    expect(result.matches, isFalse);
    expect(result.reason, contains('região protegida'));
  });

  test('reprova dimensões diferentes', () async {
    final expected = await _png(width: 10, height: 10, pixels: const {});
    final actual = await _png(width: 11, height: 10, pixels: const {});

    final result = await compareGoldenPngBytes(actual, expected);

    expect(result.matches, isFalse);
    expect(result.reason, contains('Dimensões diferentes'));
  });
}
