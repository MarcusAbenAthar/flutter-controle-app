#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "[Fênix] Saída do formatador para auditoria..."
dart format --output=show lib/src/application/ride_event_engine.dart lib/src/data/ride_firestore_codec.dart lib/src/domain/acceptance_policy.dart lib/src/domain/ride_cycle_matcher.dart lib/src/domain/ride_lifecycle.dart test/domain/n_report_controls_test.dart
echo "[Fênix] Conferindo formatação..."
dart format --output=none --set-exit-if-changed lib test
echo "[Fênix] Análise estática..."
flutter analyze --no-fatal-infos --fatal-warnings
echo "[Fênix] Testes..."
flutter test --reporter expanded
echo "[Fênix] Verificação concluída."
