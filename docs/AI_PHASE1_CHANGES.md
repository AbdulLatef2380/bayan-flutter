# Phase 1 — Hardening (what changed)

- New `packages/bayan_core/lib/src/smart_ai_text.dart`: versioned `normalize` (v2: Arabic-Indic and Persian digits, ٫ ٬ separators, diacritics, tatweel, zero-width marks, ى/ی/ک/ؤ/ئ), whole-word keyword matching with Arabic prefixes and English plurals, and `extract` which separates date, labelled reference, currency and amount.
- `BayanSmartAiEngine`: rules are resolved against the real chart (default code only if the account is of the expected type and name; otherwise by name hints; otherwise the rule does not fire). Utilities now map to the Utilities account.
- Conflicts abstain (e.g. rent + electricity, fuel + vehicle); near-ties in history abstain.
- History learning votes once per entry for the expense/revenue account only; cash/bank lines are ignored.
- New optional `allowedTypes` on `suggestAccountForDescription`.
- `parseNaturalLanguageEntry` returns null instead of inventing accounts, never copies a historical amount, requires a collection/payment verb for receivable/liability directions, and lists `uncertainFields` (`amount`, `date`, `direction`) for review. It still returns only a `ParsedJournalDraft`.
- Confidence is exposed as `confidenceLabel` (high/medium/low) with `isCalibrated == false`; the UI no longer shows percentages.
- Tests: `test/smart_ai_phase1_test.dart` (23 cases) + `test/fixtures/ai_classification_fixtures.dart` (reference set).
