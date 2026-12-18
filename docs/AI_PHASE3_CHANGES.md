# Phase 3 — Local classifier in Dart (what changed)

## Core (`bayan_core/lib/src/ai/`)
- `linear_model.dart` — `AiLinearModel`: sparse softmax model over hashed TF-IDF features (only features seen in training are stored). Binary format with magic/version, strict bounds checks; `fromBytes` returns `null` for truncated, oversized, wrong-version or malformed data. Hard cap `maxBytes = 4 MB`, max 64 classes. `compatibleWith` rejects another feature/normalizer version or any class account that is missing / of the wrong type.
- `account_classifier.dart` — `AccountClassifier.train` (class-balanced SGD, fixed seed → deterministic), `classify` (abstains on: no known features, weak leader, near-tie), `AiTrainingReport`.
  - Data rules: rejected rows and rows without a target are ignored; duplicate fingerprints count once; classes with fewer than 10 examples (or beyond the 64 largest) are left to the rules.
  - Split: stratified, deterministic, by fingerprint hash (no description can sit on both sides).
  - Baseline = what the previous engine suggested at decision time (`suggested_account_code`) on the same validation rows; "no suggestion" counts as a miss.
  - Gates (spec 6.4, `AiTrainingConfig` defaults): ≥100 labelled, ≥10 per class, ≥20 validation rows, macro-F1 ≥ 0.80, ≥ +0.03 over baseline, ≤ 4 MB. Per-class precision is reported; < 0.5 is a warning.
  - Feature pruning (by document frequency) keeps the artifact under the cap instead of growing it.

## App
- `AiRepository`: `loadTrainingExamples` (current feature/normalizer versions only), `saveAndActivate` (one active + exactly one `archived` backup, in a transaction), `rollback`, `loadActiveModel` (verifies SHA-256 and format; returns null instead of throwing).
- `BayanAiService`: `trainModel` (needs AI + consent + `ai_training_enabled`; drops labels whose account no longer exists with the right type; trains in `Isolate.run`; activates only if all gates pass), `rollbackModel`, `suggest` (inference needs only AI + consent; null when no model, incompatible chart, damaged model, or abstention), audit `AI_MODEL_TRAINED / ACTIVATED / ROLLED_BACK` with ids and metrics only.
- UI: Settings → "Train local model now" / rollback / active-model details; the feedback bar shows the local model's suggestion when it differs from the draft (accepting it records a correction; it never edits or posts the entry).
- No new dependencies, no network code (`grep` for `dart:io`, `http`, `Socket` in the AI files is empty).

## Tests added
`packages/bayan_core/test/account_classifier_test.dart`, `app/test/ai_model_runtime_test.dart`. The corpora are **synthetic** and only exercise mechanics (gates, serialization, rollback, abstention); they say nothing about real accuracy (spec §12 — a real, de-identified Arabic/English review set is still required).

## Not verified here
No Dart/Flutter SDK in the sandbox: nothing compiled or ran. Run `dart analyze && dart test` in `packages/bayan_core`, then `flutter analyze && flutter test` in `app`.

## Open items
- Measure classification latency on low-end Android and DB size at 100/1,000/10,000 examples (spec 10.2).
- `engine` rule/history path is not yet merged with the model by the §5.2 priority policy; the model is shown as a separate hint.
- Only `expense_account` is trained from the UI; revenue/asset/liability contexts wait for the evaluation gate.
