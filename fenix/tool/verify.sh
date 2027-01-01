#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "[Fênix] Diagnóstico temporário de formatação do teste de relatórios..."
dart format test/domain/ride_reports_test.dart
git diff -- test/domain/ride_reports_test.dart
echo "[Fênix] Diagnóstico temporário de formatação dos testes de relatório e Hoje..."
dart format test/domain/ride_reports_test.dart test/presentation/fenix_home_page_test.dart
git diff -- test/domain/ride_reports_test.dart test/presentation/fenix_home_page_test.dart
echo "[Fênix] Conferindo formatação..."
dart format --output=none --set-exit-if-changed lib test
echo "[Fênix] Análise estática..."
flutter analyze --no-fatal-infos --fatal-warnings
echo "[Fênix] Testes..."
flutter test --reporter expanded
echo "[Fênix] Verificação concluída."
