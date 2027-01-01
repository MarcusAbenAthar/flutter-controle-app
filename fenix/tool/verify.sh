#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "[Fênix] Capturando diff do formatador da navegação..."
dart format lib/src/composition/fenix_bootstrap.dart lib/src/presentation/fenix_shell.dart lib/src/presentation/reports_page.dart lib/src/presentation/rides_page.dart test/presentation/fenix_shell_test.dart
git diff -- lib/src/composition/fenix_bootstrap.dart lib/src/presentation/fenix_shell.dart lib/src/presentation/reports_page.dart lib/src/presentation/rides_page.dart test/presentation/fenix_shell_test.dart
echo "[Fênix] Conferindo formatação..."
dart format --output=none --set-exit-if-changed lib test
echo "[Fênix] Análise estática..."
flutter analyze --no-fatal-infos --fatal-warnings
echo "[Fênix] Testes..."
flutter test --reporter expanded
echo "[Fênix] Verificação concluída."
