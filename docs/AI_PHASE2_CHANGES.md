# Phase 2 — Feedback persistence (what changed)

Scope follows spec §11 (phase 2) and §7. No classifier yet (phase 3).

## Database (schema 7 → 8)
- `AppDatabase.schemaVersion = 8`. Tables `ai_feedback_examples` and `ai_models` are created in `onCreate` **and** `onUpgrade (from < 8)`; existing tables/rows are untouched.
- Unique index on `(task_type, feature_schema_version, input_fingerprint)` so the same input is stored once (a later decision replaces the earlier one). Indexes on `task_type`, `target_account_code`, `created_at`.
- No column holds description text; only the hashed feature blob and a fingerprint.
- Reset policy: `freshBooks()` and `eraseAllData()` delete examples and models of that company (a model must not keep learning from replaced/deleted books).

## Core (`bayan_core`)
- `src/ai/ai_feature_vectorizer.dart`: `AiFeatureVectorizer` (schema v1: word unigrams + bigrams, hashed to 2^18, numeric tokens dropped, FNV-1a), `AiFeatureVector` with compact binary `toBytes` / `countsFromBytes` (rejects truncated or wrong-schema data).

## App
- `services/ai_repository.dart`: upsert/stats/active-model info/clear, bound to one company DB.
- `services/bayan_ai_service.dart`: `recordDecision` gates on AI enabled + consent + **new** `ai_training_enabled`, validates the target account exists and has the right type for the task (`E`/`R`/`A`/`L`), never touches the journal, audits ids only (`AI_SUGGESTION_ACCEPTED|CORRECTED|REJECTED`, `AI_TRAINING_DATA_CLEARED`).
- `providers/ai_providers.dart`: providers rebuilt when the active company changes.
- Settings: `ai_training_enabled` (default **false**, separate from `ai_learn_history`), audit `AI_TRAINING_POLICY`; settings tile with stored-example counts and "delete learning data and model".
- Smart AI screen: accept / change account / reject bar under the generated draft (`widgets/ai_feedback_bar.dart`). Posting is unchanged and still goes through `BooksNotifier.postEntry`.

## Tests added
`app/test/ai_database_migration_test.dart`, `ai_company_isolation_test.dart`, `ai_feedback_flow_test.dart`, `packages/bayan_core/test/ai_feature_vectorizer_test.dart`.

## Not verified here
No Dart/Flutter SDK in the authoring sandbox: nothing was compiled or run. Run `tool/ai_baseline.sh` / CI (`dart analyze`, `dart test`, `flutter test`) before accepting the phase gate.

## Known gaps / next
- Deleting a single account does not yet invalidate examples that target it; phase 3 must re-validate every example against the live chart before training.
- Backups appear to be text/CSV exports, so models are not in them; confirm when phase 3 stores artifacts.
- Gate (spec §11): v7 upgrade, company isolation, training-off, deletion, no raw text — covered by the tests above once they pass.
