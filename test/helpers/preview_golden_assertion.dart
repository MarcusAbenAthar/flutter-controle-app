import 'package:flutter_test/flutter_test.dart';

import 'fontes_preview.dart';
import 'golden_tolerance_comparator.dart';

/// Compara previews com tolerância apenas para diferenças de rasterização e
/// contornos; as regiões internas de dados permanecem RGBA-exatas.
Future<void> expectPreviewGolden({
  required Finder finder,
  required String goldenPath,
  required String testFile,
}) async {
  if (!goldenComparavel(goldenPath)) return;

  final comparadorOriginal = goldenFileComparator;
  goldenFileComparator = GoldenToleranceLocalFileComparator(
    Uri.base.resolve('test/$testFile'),
    protectedRegions: regioesCriticasPreview(goldenPath),
    maxChangedPixelRatio: 0.0075,
  );
  try {
    await expectLater(finder, matchesGoldenFile(goldenPath));
  } finally {
    goldenFileComparator = comparadorOriginal;
  }
}
