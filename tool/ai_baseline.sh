#!/usr/bin/env bash
# Phase 0 - reproducible baseline for the Bayan AI engine.
# Usage: tool/ai_baseline.sh [output.md]
# Static metrics always run. Dart/Flutter steps run only when the toolchain exists.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/docs/AI_BASELINE_RUN.md}"
CORE="$ROOT/packages/bayan_core"
{
  echo "# AI baseline run"
  echo
  echo "- date (UTC): $(date -u +%FT%TZ)"
  echo "- git commit: $(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo 'n/a (not a git checkout)')"
  echo "- schemaVersion: $(grep -rho 'schemaVersion[^;]*;' "$ROOT/app/lib/data/app_database.dart" 2>/dev/null | head -1)"
  echo
  echo "## Static metrics"
  for f in "$CORE"/lib/src/smart_ai_*.dart; do
    printf -- "- %s: %s lines, %s bytes\n" "${f#$ROOT/}" "$(wc -l <"$f")" "$(wc -c <"$f")"
  done
  for f in "$CORE"/test/smart_ai_*_test.dart; do
    printf -- "- %s: %s test cases\n" "${f#$ROOT/}" "$(grep -cE "^\s*test\(" "$f")"
  done
  echo
  echo "## Dependencies (app/pubspec.yaml) - ML/OCR related"
  grep -nEi "tflite|onnx|ml_?kit|tesseract|tensorflow|fasttext" "$ROOT/app/pubspec.yaml" || echo "- none"
  echo
  echo "## Toolchain steps"
  if command -v dart >/dev/null 2>&1; then
    (cd "$CORE" && dart pub get >/dev/null 2>&1; echo '### dart analyze'; dart analyze 2>&1 | tail -20; echo '### dart test (smart_ai*)'; dart test test/smart_ai_engine_test.dart test/smart_ai_phase1_test.dart 2>&1 | tail -40)
  else
    echo "- dart not installed: analyze/test NOT run"
  fi
  if command -v flutter >/dev/null 2>&1; then
    echo "- run manually for sizes: (cd app && flutter build apk --release --split-per-abi) and note APK/DB sizes"
  else
    echo "- flutter not installed: APK size NOT measured"
  fi
} > "$OUT"
echo "wrote $OUT"
