# Phases 4 and 5 — Duplicate Detector v2 and Robust Anomaly v2 (what changed)

Scope follows spec §8.1, §8.2 and §11 (phases 4–5). Phases 0–3 are untouched.
Both detectors are pure Dart in `bayan_core/lib/src/ai/`, use no model and no
network, never write to the journal, and never block posting.

## Phase 4 — `duplicate_detector.dart`
- `DuplicateDetector.detect(entries, {config, partyOf})` → `DuplicateReport` (`matches`, `groups`, `pairsScored`, `truncated`).
- **Gate:** same currency and amount within tolerance (0.01 base; 0.1 % for foreign currency, FX rounding). **Candidate:** within `dateWindowDays` (default 2) **or** same reference number.
- **Signals** (each with an Arabic + English explanation, `DuplicateMatch.matchedSignals`): amount 0.30, reference 0.30, party 0.20 (only when the caller supplies `partyOf`), date ≤ 0.15 (decays with distance), debit/credit accounts ≤ 0.15, description similarity ≤ 0.15 (normalized tokens, digits excluded).
- **Conflicts subtract:** different reference −0.40, different party −0.25 (monthly rent, or invoices 1042 vs 1043 with equal amounts, are not reported).
- **Levels:** `probable` ≥ 0.60, `high` ≥ 0.85. Never "confirmed".
- **Excluded:** reversal entries, non-positive totals (and below `minAmount`), mirrored pairs (one entry undoes the other).
- **Bounds:** blocking by currency + amount bucket; `maxBucketSize` 100, `maxEntries` 20 000; `truncated` is reported.
- `DuplicateEvaluation.evaluate(report, labelledPairs)` → precision / recall / F1 (spec phase 4 acceptance).
- `analyzeFinancialHealth` now uses it: the old `date|amount` signature check is gone; the insight counts *groups* (three identical postings = 1) and shows the strongest match's explanation.

## Phase 5 — `anomaly_detector.dart`
- `AnomalyDetector.detect(entries, {config, dismissedEntryIds})` → `AnomalyReport` (`flags`, `groupsEvaluated`, `groupsSkippedSmallSample`, `truncated`).
- Each journal line is compared only with peers of the **same account + currency + direction**, within `lookbackDays` (365). Reversal entries are neither flagged nor used as peers; unreadable dates are skipped.
- **Minimum 8 peers** (`minSample`) — no statistical alert below that, and sensitivity never relaxes it.
- **Method:** modified z-score from median/MAD (default 3.5); IQR fence (Q3 + 3·IQR) when MAD = 0; plain ratio (≥ 5×) when peers are identical. Upper outliers only.
- **Materiality:** excess over the median must be ≥ 50 % of the median (and ≥ `materialAbsolute`, default 0).
- Every `AnomalyFlag` carries the method, score, threshold, peer count, median, spread, peer min/max, up to 3 reference entry ids, and `explainAr()/explainEn()`.
- Sensitivity maps to the robust-z threshold in `BayanSmartAiEngine`: conservative 4.5, balanced 3.5, aggressive 2.5. (`AiUserProfile.zScoreThreshold` is kept for compatibility but no longer drives detection.)
- "Not an anomaly": the core accepts `dismissedEntryIds` (never flagged, still valid peers). Persisting the user's choice is **not** wired in the app yet.

## Behaviour changes to be aware of
- With fewer than 9 entries on an account/direction/currency, no outlier insight is produced (previously 4 entries were enough with a global Z-score).
- `smart_ai_engine_test.dart` was adjusted: the outlier fixture now has 8 comparable ordinary entries and the big purchase is posted on the same account (5150/1010) as its peers.
- User-facing strings that mentioned Z-Score (terms, chat answer, Smart AI screen help) now describe the MAD/IQR method.

## Tests added
`packages/bayan_core/test/duplicate_detector_test.dart`, `packages/bayan_core/test/anomaly_detector_test.dart`. The labelled review set in the duplicate test is **synthetic** (it exercises the precision/recall mechanics only); real precision/recall must be measured on a de-identified review set (spec §12).

## Not verified here
No Dart/Flutter SDK in the sandbox: nothing was compiled or run. The detector arithmetic used by the tests was re-checked with a Python port, but run `dart analyze && dart test` in `packages/bayan_core`, then `flutter analyze && flutter test` in `app`.

## Open items
- Persist "not an anomaly" per company (needs a table/migration; spec §8.2).
- Surface the duplicate/anomaly explanation and reference entries in a dedicated review screen instead of one insight line.
- Pass real party keys (`partyOf`) from the app once entries are linked to customers/suppliers.
- Phase 6 (forecast validation) is next.
