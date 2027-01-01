#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "[Fênix] Diagnóstico temporário: formatar e exibir patch do orçamento..."
dart format lib/src/presentation/budget_page.dart test/presentation/budget_page_test.dart
git diff -- lib/src/presentation/budget_page.dart test/presentation/budget_page_test.dart
echo "[Fênix] Conferindo formatação..."
dart format --output=none --set-exit-if-changed lib test
echo "[Fênix] Análise estática..."
flutter analyze --no-fatal-infos --fatal-warnings
echo "[Fênix] Testes..."
flutter test --reporter expanded
echo "[Fênix] Verificação concluída."
