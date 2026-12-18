# Bayan AI Engine — Phase 0 baseline

Reproduce with `tool/ai_baseline.sh` (writes `docs/AI_BASELINE_RUN.md`; runs `dart analyze` / `dart test` and prints sizes when the toolchain is installed, otherwise reports what was skipped).

## State of the uploaded `main` (before changes)

| Item | Value |
|---|---|
| `smart_ai_engine.dart` | 1,453 lines |
| `smart_ai_engine_test.dart` | 7 test cases |
| `AppDatabase.schemaVersion` | 7 |
| ML / inference dependencies in `app/pubspec.yaml` | none (only `google_mlkit_text_recognition`, Latin script, used by OCR) |
| Training / model / feedback tables | none |

## Defects confirmed in the code (basis for Phase 1)

1. Utilities keywords (electricity, water, internet) were hard-wired to `5150`, while `defaultChart` defines `5120 Utilities expense`.
2. Rules returned fixed codes; a custom chart reusing a code for another meaning would receive a wrong suggestion.
3. History learning voted from every line of an entry, including cash/bank counterparts (down-weighted, not excluded), once per line.
4. `extractAmount` took the first number, so `2026-12-18` or `رقم 1042` could become the amount.
5. Fallbacks such as `?? accounts.first` / `accounts.last` could produce a draft with an arbitrary account.
6. A receivable keyword alone produced `Dr receivable / Cr cash` (wrong direction for a collection).
7. Confidence values were fixed constants shown to users as percentages.
8. Historical amount was copied into the draft when the text had none.

## Not measured in this environment

The sandbox had no Dart/Flutter SDK and no network, so these are **not** measured and must be run once with the script / CI: `dart analyze`, `dart test` results, release APK size, database size.
