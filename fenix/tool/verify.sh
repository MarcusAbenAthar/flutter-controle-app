#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "[Fênix] Capturando diff do formatador..."
dart format lib/src/presentation/account_page.dart test/presentation/account_page_test.dart
git diff -- lib/src/presentation/account_page.dart test/presentation/account_page_test.dart
echo "[Fênix] Conferindo formatação..."
dart format --output=none --set-exit-if-changed lib test
echo "[Fênix] Análise estática..."
flutter analyze --no-fatal-infos --fatal-warnings
echo "[Fênix] Testes..."
flutter test --reporter expanded
echo "[Fênix] Verificação concluída."
