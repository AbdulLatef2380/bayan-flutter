# Phase 8 — Release Gate (spec §11 phase 8, §14)

Reproduce: `tool/release_gate.sh` (writes `docs/AI_RELEASE_GATE_RUN.md`; exit 1 on any FAIL; steps without a toolchain are reported SKIPPED, never PASS).
CI (`.github/workflows/ci.yml`) now also builds the arm64 split APK, fails above 100 MB, writes the size to the job summary, and runs the static checks.

## Verified here by static inspection (no Dart/Flutter SDK, no network in the sandbox)
| Gate item | Result |
|---|---|
| No network code in the AI layer (core `ai/`, `smart_ai_*`, app AI services/providers/widgets) | PASS |
| No native ML/OCR dependency (TFLite/ONNX/FastText/Tesseract) in `app/pubspec.yaml` | PASS |
| AI services never write `journal_*` tables; posting only via `BooksNotifier.postEntry` after a confirm dialog | PASS |
| `schemaVersion` 8; `ai_feedback_examples` / `ai_models` created on fresh install and in `from < 8` | PASS |
| `ai_training_enabled` default false, separate from `aiLearnFromHistory` | PASS |
| `freshBooks()` / `eraseAllData()` clear AI examples and models | PASS |
| Seven audit events from §9 present | PASS |
| Unused dependencies | **Fixed**: `intl` was declared in `app/pubspec.yaml` but never imported; removed (still pulled transitively by `flutter_localizations`; lock entry changed to `transitive`). `sqlite3_flutter_libs` is intentionally kept (native SQLite for Drift). |
| FTS5 / OCR | No index and no OCR adopted (Phase 7 decision), so nothing extra ships |

## NOT verified — must be run once on a machine with the toolchain
1. `cd packages/bayan_core && dart pub get && dart analyze && dart test`
2. `cd app && flutter pub get && flutter analyze && flutter test` (includes v7→v8 migration, company isolation, feedback flow, model runtime, FTS5 probe on the real SQLite build)
3. `flutter build apk --release --target-platform android-arm64 --split-per-abi` → record the size; must be ≤ 100 MB. Compare with the Phase 0 baseline (same command on the original `main`): AI-attributed increase target ≤ 5 MB.
4. DB size at 100 / 1,000 / 10,000 training examples, and classification latency on a low/mid Android device (§10.2 items 3–4).
5. Manual regression: journal posting, import/export, backup/restore, two-company switch, role without posting permission, closed period.
6. `intl` removal: after `flutter pub get` confirm the resolved lock is unchanged apart from the `transitive` flag.

## Release decision
**Not releasable yet**: static gate passes, but analyze/test/APK-size evidence (items 1–5) does not exist. Phase 7 OCR acceptance is also still open (no real invoice set), which is allowed by §11 because OCR is optional and not shipped in v1.

## Audit addendum (full static review of phases 0–7)
**Defects found and fixed**
1. **Compile error** — `packages/bayan_core/lib/src/ai/ai_feature_vectorizer.dart` imported `'smart_ai_text.dart'` (resolves to a non-existent `src/ai/smart_ai_text.dart`); fixed to `'../smart_ai_text.dart'`. This would have broken `dart analyze`, every core test and the app build. `tool/release_gate.sh` now fails on any unresolved relative / `package:bayan_*` import.
2. **Dead production code** — `Fts5Probe` was in `app/lib/services` but used only by its test (v1 ships no FTS index). Moved into `app/test/fts5_probe_test.dart`.
3. **Duplicated SQL** — the `ai_feedback_examples` / `ai_models` DDL and indexes were copy-pasted in `onCreate` and in `from < 8`; both now call one `_createAiTables()`, so fresh installs and upgraded databases cannot drift.
4. Gate script gained two checks: import resolution and "no unreferenced Dart files".

**Reviewed, no defect found:** no TODO/FIXME/print; no undeclared package imports; no unused imports/aliases; every AI module is used by production code; brace/paren balance of all touched files; CI YAML parses.

**Deviations from the spec's file list (intentional, not defects)** — normalizer stays in `smart_ai_text.dart` (`SmartTextTools.normalize`, covered in `smart_ai_phase1_test.dart`) instead of `ai_text_normalizer.dart`; anomaly detector is `anomaly_detector.dart` (not `robust_anomaly_detector.dart`) with its own test; no separate `ai_result_models.dart` (result types live next to their producers).

**Improvements left for you to decide (not changed)**
- `ci.yml` runs `flutter analyze --no-fatal-infos --no-fatal-warnings`, so warnings never fail CI. The gate asks for a clean analyze; switching to fatal warnings is recommended once the first real run is clean.
- The new CI size step builds a second (arm64) APK next to the existing universal one: longer CI, but it is the only measurement that matches the 100 MB criterion.
- Very large files (`smart_ai_screen.dart` ≈ 97 KB, `settings_screen.dart` ≈ 73 KB, `app_providers.dart` ≈ 66 KB, `app_database.dart` ≈ 80 KB) are hard to maintain; splitting is optional refactoring.
- Training rows carry no `company_id`; isolation relies on one SQLite file per company (matches the app's architecture and `ai_company_isolation_test.dart`). Keep it that way if company storage ever moves into one file.

**Still unprovable without a toolchain:** that the code compiles beyond the import fix above, that tests pass, APK size, device latency. Static review cannot replace `dart analyze` / `flutter test`.
