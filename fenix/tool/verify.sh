#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "[Fênix] Diagnóstico do formatador do orçamento..."
dart format --output=show lib/src/domain/private_fare_calculator.dart
echo "[Fênix] Conferindo formatação..."
dart format --output=none --set-exit-if-changed lib test
echo "[Fênix] Análise estática..."
flutter analyze --no-fatal-infos --fatal-warnings
echo "[Fênix] Testes..."
flutter test --reporter expanded
echo "[Fênix] Verificação concluída."
