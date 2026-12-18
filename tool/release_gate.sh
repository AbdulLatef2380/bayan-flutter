#!/usr/bin/env bash
# Phase 8 - Bayan AI Engine v1 release gate (spec section 11 phase 8, section 14).
# Usage: tool/release_gate.sh [--skip-build]
# Static checks always run. Dart/Flutter steps run when the toolchain exists.
# Exit code 1 if any check FAILS; steps that could not run are reported as SKIPPED (not as passed).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CORE="$ROOT/packages/bayan_core"; APP="$ROOT/app"
OUT="$ROOT/docs/AI_RELEASE_GATE_RUN.md"
CAP=$((100*1024*1024)); AI_CAP=$((5*1024*1024))
fail=0; : > "$OUT"
say(){ echo "$*" | tee -a "$OUT"; }
ok(){ say "- PASS: $*"; }
bad(){ say "- FAIL: $*"; fail=1; }
skip(){ say "- SKIPPED: $*"; }

say "# AI release gate run - $(date -u +%FT%TZ)"; say

say "## Static checks"
# 1. no network code in the AI layer
if grep -nE "dart:io|HttpClient|package:http|WebSocket|Socket\.connect" \
   "$CORE"/lib/src/ai/*.dart "$CORE"/lib/src/smart_ai_*.dart \
   "$APP"/lib/services/ai_repository.dart "$APP"/lib/services/bayan_ai_service.dart \
   "$APP"/lib/providers/ai_providers.dart "$APP"/lib/widgets/ai_*.dart >/dev/null; then
  bad "network/io API referenced in the AI layer"; else ok "no network API in the AI layer"; fi
# 2. no native ML runtime
if grep -nEi "tflite|onnx|tensorflow|fasttext|tesseract" "$APP/pubspec.yaml" >/dev/null; then
  bad "native ML/OCR runtime in app/pubspec.yaml"; else ok "no native ML runtime dependency"; fi
# 3. AI never writes journal tables directly
if grep -nE "INSERT INTO (journal_entries|journal_lines)|UPDATE (journal_entries|journal_lines)" \
   "$APP"/lib/services/ai_repository.dart "$APP"/lib/services/bayan_ai_service.dart >/dev/null; then
  bad "AI services write journal tables directly"; else ok "AI services do not write journal tables"; fi
# 4. posting goes through BooksNotifier.postEntry
grep -q "booksProvider.notifier).postEntry" "$APP/lib/screens/smart_ai_screen.dart" \
  && ok "AI screen posts through BooksNotifier.postEntry" || bad "postEntry path not found in smart_ai_screen"
# 5. schema v8, training default off
grep -q "schemaVersion => 8" "$APP/lib/data/app_database.dart" && ok "schemaVersion = 8" || bad "schemaVersion is not 8"
grep -q "aiTrainingEnabled = false" "$APP/lib/providers/app_providers.dart" && ok "ai_training_enabled defaults to false" || bad "training default is not false"
# 6. reset paths clear AI data
n=$(grep -c "DELETE FROM ai_models" "$APP/lib/data/app_database.dart")
[ "$n" -ge 2 ] && ok "freshBooks/eraseAllData clear ai_models ($n sites)" || bad "reset paths do not clear AI models"
# 7. audit events
for e in AI_SUGGESTION_ACCEPTED AI_SUGGESTION_CORRECTED AI_SUGGESTION_REJECTED AI_MODEL_TRAINED AI_MODEL_ACTIVATED AI_MODEL_ROLLED_BACK AI_TRAINING_DATA_CLEARED; do
  grep -rq "$e" "$APP/lib" && ok "audit event $e present" || bad "audit event $e missing"; done
# 8. declared dependencies never imported (sqlite3_flutter_libs / flutter_localizations are native/implicit)
for p in $(sed -n '/^dependencies:/,/^dev_dependencies:/p' "$APP/pubspec.yaml" | grep -E '^  [a-z_0-9]+:' | sed 's/^  \([a-z_0-9]*\):.*/\1/'); do
  case "$p" in flutter|bayan_core|sqlite3_flutter_libs) continue;; esac
  grep -rqE "package:$p/" "$APP/lib" "$APP/test" || bad "dependency '$p' is declared but never imported (remove or justify)"
done
# 9. every relative / package:bayan_* import must resolve (catches typos the SDK would reject)
python3 - "$ROOT" <<'PY' && ok "all relative and bayan package imports resolve" || bad "unresolved import (see output above)"
import re,glob,os,sys
root=sys.argv[1]; bad=0
for f in glob.glob(root+'/**/*.dart',recursive=True):
    if '/build/' in f: continue
    for m in re.finditer(r"^(?:import|export|part) '([^']+)'",open(f).read(),re.M):
        p=m.group(1)
        if p.startswith('package:bayan_pro/'): r=root+'/app/lib/'+p[18:]
        elif p.startswith('package:bayan_core/'): r=root+'/packages/bayan_core/lib/'+p[19:]
        elif p.startswith(('package:','dart:')): continue
        else: r=os.path.normpath(os.path.join(os.path.dirname(f),p))
        if not os.path.exists(r): print('UNRESOLVED',f,p); bad=1
sys.exit(bad)
PY
# 10. app/lib files referenced by nothing (dead files)
dead=0
for f in $(find "$APP/lib" "$CORE/lib/src" -name '*.dart'); do
  b=$(basename "$f"); grep -rlq "$b" "$APP/lib" "$APP/test" "$CORE/lib" "$CORE/test" --include=*.dart --exclude="$b" || { say "- FAIL: unreferenced file $f"; dead=1; }
done
[ $dead -eq 0 ] && ok "no unreferenced Dart files" || fail=1
say

say "## Dart / Flutter"
if command -v dart >/dev/null 2>&1; then
  (cd "$CORE" && dart pub get >/dev/null 2>&1 && dart analyze >"$OUT.tmp" 2>&1) && ok "dart analyze (core)" || { bad "dart analyze (core)"; tail -20 "$OUT.tmp" >>"$OUT"; }
  (cd "$CORE" && dart test >"$OUT.tmp" 2>&1) && ok "dart test (core)" || { bad "dart test (core)"; tail -30 "$OUT.tmp" >>"$OUT"; }
else skip "dart not installed: core analyze/test NOT run"; fi
if command -v flutter >/dev/null 2>&1; then
  (cd "$APP" && flutter pub get >/dev/null 2>&1 && flutter analyze --no-fatal-infos --no-fatal-warnings >"$OUT.tmp" 2>&1) && ok "flutter analyze" || { bad "flutter analyze"; tail -30 "$OUT.tmp" >>"$OUT"; }
  (cd "$APP" && flutter test >"$OUT.tmp" 2>&1) && ok "flutter test (incl. v7->v8 migration, isolation, FTS5 probe)" || { bad "flutter test"; tail -40 "$OUT.tmp" >>"$OUT"; }
  if [ "${1:-}" != "--skip-build" ]; then
    (cd "$APP" && flutter build apk --release --target-platform android-arm64 --split-per-abi >"$OUT.tmp" 2>&1) && {
      apk=$(ls "$APP"/build/app/outputs/flutter-apk/*arm64*release*.apk 2>/dev/null | head -1)
      sz=$(stat -c %s "$apk"); say "- APK: $apk = $sz bytes ($((sz/1024/1024)) MB)"
      [ "$sz" -le "$CAP" ] && ok "arm64 APK <= 100 MB" || bad "arm64 APK exceeds 100 MB"
      say "- Record this size next to the Phase 0 baseline; AI-attributed delta must be <= 5 MB (spec 10.1)."
    } || { bad "release build"; tail -30 "$OUT.tmp" >>"$OUT"; }
  else skip "release build (--skip-build)"; fi
else skip "flutter not installed: analyze/test/APK size NOT measured"; fi
rm -f "$OUT.tmp"
say; say "## Result: $([ $fail -eq 0 ] && echo 'no failing check (read SKIPPED items before release)' || echo 'FAILED')"
exit $fail
