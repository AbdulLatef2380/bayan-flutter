# Phase 6 — Forecast Validation (what changed) + fix for the expense account type

Scope follows spec §8.4 and §11 (phase 6). Pure Dart in `bayan_core`, no model, no network.

## Fix first: expense accounts are type `X`, not `E`
In the real chart (`accountTypes`): `A` assets, `L` liabilities, **`E` equity**, `R` revenue, **`X` expenses**.
Phases 2–3 treated expenses as `E`, so recording feedback on any real expense account was rejected as
`invalidAccount` (and equity accounts would have been accepted as "expense"). The tests used `E` too, so they never saw it.

Changed:
- `app/lib/services/bayan_ai_service.dart` — `AiTaskType.accountTypeFor[expense]` is now `'X'`.
- `app/lib/widgets/ai_feedback_bar.dart` — the feedback bar picks the P&L account of a draft with `type == 'X'`.
- Tests that used `E` for expenses now use `X`: `account_classifier_test`, `ai_feedback_flow_test`, `ai_model_runtime_test`, `ai_database_migration_test`.
- New regression tests (`ai_feedback_flow_test.dart`, group "task types match the real chart of accounts"): every task type maps to a key of `accountTypes` (expense → "Expense", revenue → "Revenue"); feedback on **every `X` account of the real `defaultChart`** is recorded; an `E` (equity) account is rejected for the expense task. These build accounts from `defaultChart`, not hand-typed types, so they cannot drift again.
- Left alone on purpose: `importer_test.dart` uses `E` for 3010 "Owner's capital" — that is correct (equity).

## Phase 6 — `packages/bayan_core/lib/src/ai/forecast_evaluator.dart`
**What is forecast:** monthly *posted* revenue (`R`: credits − debits) and expenses (`X`: debits − credits). Reversals net out. This is **not** a cash-flow forecast (`ForecastAssessment.isCashFlowForecast` is always false; UI, chat and PDF say so).

- **Completed months only.** The month of `asOf` (default `books.clock()`) and later are dropped — a partial month would drag the trend down. Gaps are zero-filled and counted (`emptyMonths`, with a warning). Last 36 months kept.
- **Minimum history:** < 6 months → no forecast (`insufficientData`); 6–11 → `trial` ("experimental", seasonality not tested); ≥ 12 → `standard`.
- **Model:** the existing OLS line is kept as the baseline (clamped at 0).
- **Walk-forward backtest:** expanding window, min training 3 months, horizons 1–3. Per horizon: MAE, WAPE (Σ|e|/Σ|actual|, null if actuals are 0) and bias, for OLS and for benchmarks — last value, mean of last 3, and seasonal-naive (same month last year; only when ≥ 3 folds exist, i.e. long history).
- **Grade** (horizon 1, needs ≥ 3 folds): WAPE ≤ 20 % good, ≤ 40 % fair, else poor; otherwise `unrated` ("not measured yet"). `beatsBenchmarks` and `seasonalBeatsOls` produce explicit warnings (e.g. a level shift where OLS lags behind "last value").
- **Range only when justified:** half-width = 80 % empirical quantile of past |errors| at that horizon. It needs ≥ 4 past errors **and** coverage measured on ≥ 4 later folds, where each fold's band is re-sized using only the folds before it (truly out-of-sample). The chart draws a range only if *every* shown point has one; otherwise none, with a warning. In practice horizon 1 gets a range from 11 months, all three horizons from ~13 months.
- **Engine:** `analyzeFinancialHealth(..., asOf:)` now uses it. `SmartHealthReport.forecastAssessment` is new; `SmartForecastPoint` gained `monthIso`, `hasBand`, `bandLevel` (defaults keep old call sites valid). The old inline OLS block and its hard-coded `1.28·SE` "confidence band" are gone. `answerQuery("forecast")` states the months used, the range (or why there is none), the WAPE, and that it is not cash flow.
- **UI:** section renamed "Revenue & Expense Projection"; help text corrected (it used to say "weighted moving average"); new validation card (data window, 1-month MAE/WAPE for both series, measured coverage, all warnings); chart legend/band appear only with a measured range; PDF export says "linear trend, not a cash-flow forecast" and lists the warnings.

## Behaviour changes to be aware of
- Previously a forecast appeared after 2 months and always had a band. Now it needs 6 *completed* months, and the band is rare on short histories. Existing books with little history will show the "needs 6 months" card.
- `smart_ai_engine_test.dart` was adjusted: 2 months now correctly yields **no** forecast.

## Tests added — `packages/bayan_core/test/forecast_evaluator_test.dart`
Month helpers; series building (partial month dropped, gap zero-fill, reversal netting, future/ non-P&L ignored, maxMonths); 5/6/12-month status; exact OLS on a perfect line (MAE/WAPE 0, naive MAE 100, mean-3 MAE 200); too-few-folds → no range; zero actuals → unrated; clamping; level-shift case (OLS MAE 23.24 vs last-value 11.11 → flagged); seasonal 24-month case (seasonal-naive MAE 0 → reported); range calibration/coverage numbers (16-month series: half-width 41.6, 9 coverage tests); range withheld at 10/11 months; engine integration (8 months trial without range; partial month ignored; 16 months with range; < 6 months chat message).
The expected numbers were computed with an independent Python port of the same algorithm.

## Not verified here
No Dart/Flutter SDK in the sandbox: **nothing was compiled or run**. Run `dart analyze && dart test` in `packages/bayan_core`, then `flutter analyze && flutter test` in `app`. The synthetic series only exercise the mechanics; real accuracy/coverage must be measured on de-identified real books (spec §12).

## Open items / next
- Phase 7 (FTS5 search check, Arabic OCR evaluation) and phase 8 (release gate, APK size).
- Holt-Winters / damped trend were not added: they need ≥ 2 seasons of data and only pay off if the seasonal-naive warning shows up on real books.
- Pass `asOf` from the app if a fiscal-calendar "as of" date is ever needed (defaults to the books' clock).
