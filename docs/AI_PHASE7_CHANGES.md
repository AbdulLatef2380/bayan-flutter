# Phase 7 — Search (FTS5 check) and Arabic OCR evaluation

Scope: spec §8.3 and §11 phase 7. `notice_ocr_service.dart` is **unchanged** (spec: OCR is an optional, separate stage).
No new dependencies. Nothing here compiled/ran Dart (no SDK in the sandbox) — run the usual `dart analyze/test`, `flutter analyze/test`.

## 1. Search
**Finding.** The journal and chart-of-accounts screens used `toLowerCase().contains(q)`: no Arabic normalization, single phrase only, no amount search.

**Change.** `bayan_core/lib/src/ai/local_search.dart` (`LocalSearch.searchEntries / searchAccounts`) — same versioned normalizer as the classifier (digits ٣/۳→3, أإآ→ا, ى→ي, ة→ه, diacritics/tatweel dropped, case-insensitive); every query word must occur, in any order; entries match on id, date, description, account code/name and line amount. `books_screen.dart` (journal + accounts) now uses it.

**Documented improvement** (`local_search_test.dart`, 9 cases: no-hamza `ايجار`, `فاتوره`, reordered words, diacritics, Arabic-Indic date and amount, Latin account name…): expected entries found 9/9 vs **1/9** for the previous search (only the case-insensitive Latin query already worked); the test also asserts the new search never loses a result the old one found. Smoke test: 20 000 entries searched < 3 s.

## 2. FTS5
- `app/test/fts5_probe_test.dart` (the probe class lives in the test; moved out of `app/lib` in the Phase 8 audit because v1 ships no FTS index) — creates/drops a temp FTS5 table, checks an Arabic and a Latin word, returns `Fts5Result` (never throws, leaves nothing behind). `fts5_probe_test.dart` runs it and prints the result for the runtime it runs on. **Run it on a real Android device build** — that is the only answer that matters (`sqlite3_flutter_libs` is expected to include FTS5, not verified here).
- Evidence gathered with Python's SQLite 3.53 (FTS5 present), `unicode61 remove_diacritics 2`: exact `إيجار` ✓, `Rent`/`rent` ✓, but `ايجار` ✗, `فاتوره` ✗, diacritised `تسويق` ✗, `1500` vs `١٥٠٠` ✗. So **raw FTS5 would not beat the new search**; it would only be worth it if text is stored pre-normalized and queries pass through the same normalizer.
- **Decision for v1: no FTS index** (no table, no migration). Revisit only if profiling on real books shows the linear search is too slow (it was far from that at 20 000 entries). If revisited: index normalized text in an external-content FTS5 table, behind the probe.

## 3. Arabic OCR evaluation
**What exists.** `NoticeOcrService` uses ML Kit with `TextRecognitionScript.latin`, so Arabic invoices are not really supported. To my knowledge ML Kit's text recognizer has no Arabic script at all (Latin, Chinese, Devanagari, Japanese, Korean) — confirm in its current docs. An Arabic engine therefore means a different library (Tesseract is the candidate in the spec).

**Harness.** `tool/ocr_eval/ocr_eval.py` (+ README below): CER, and exact-value recall of **amount / date / invoice number** (Arabic-Indic digits and separators normalized; one wrong digit = miss), time/image, per-subset table, list of misses. `--gen` makes synthetic invoices; `--run` scores any folder with a `truth.json`; `--from-txt` scores another engine's dumped text.

**Run here** — Tesseract 5.3.4, `ara` (tessdata_fast, 1.4 MB) + `eng`, 40 **synthetic** images (DejaVu Sans renders, 4 subsets × 10; "noisy" = ±2.5° rotation + blur + salt-pepper). Amount / date recall:

| lang | psm | clean, Latin digits | noisy, Latin digits | clean, Arabic-Indic digits | noisy, Arabic-Indic |
|---|---|---|---|---|---|
| ara+eng | 6 | 100 / 100 % | 90 / 90 % | **0 / 0 %** | **0 / 0 %** |
| ara+eng | 4 | 100 / 100 % | 70 / 80 % | 0 / 0 % | 0 / 0 % |
| ara+eng | 11 | 100 / 100 % | 40 / 100 % | 0 / 0 % | 0 / 0 % |
| ara | 6 | 100 / 100 % | 50 / 40 % | 0 / 0 % | 0 / 0 % |

`ara` alone also fails on the Latin invoice number (0 %); adding `eng` fixes it (90–100 %). ~0.1–0.3 s/image on this machine (not a phone). Example failure: `٢٠٢٦-١٠-٠٢` came back as `7”5."-. إدلاء.`.

**What this does and does not show.** It shows the harness works and that, in this setup, Tesseract-ara handles Latin digits on clean images but **cannot be trusted with Arabic-Indic numerals** and degrades fast with noise/rotation. It does **not** measure real-world accuracy: synthetic one-font renders are neither real invoices nor real phone photos (spec §12 forbids announcing accuracy from synthetic data).

**Gate status — phase 7 OCR acceptance is NOT met, and no OCR is adopted:**
- no real, de-identified Arabic invoice photos were available → no real digit/date/amount accuracy;
- APK/AAB size with a Tesseract Flutter plugin (native libs per ABI + traineddata) was **not measured** — needs a Flutter build;
- plugin choice not evaluated (no network here).

**To close the gate:** (1) collect 50–100 de-identified invoice/receipt photos (mixed Arabic/Latin digits, thermal paper, skew, low light) with a `truth.json`; (2) run `ocr_eval.py --run` for Tesseract (`ara+eng`, try `tessdata_best`) and dump other candidates' text for `--from-txt`; (3) build a release APK with the candidate and record the size delta against the 100 MB cap; (4) adopt only if amount/date recall on the real set is acceptable. Whatever is adopted, OCR output must stay a **draft the user confirms** (amount, date and number shown as editable fields) — never auto-posted.

## Not verified here
Dart/Flutter compile and tests; FTS5 on the app's bundled SQLite; anything about phone performance or APK size.

## Next
Phase 8 (release gate: analyze, tests, release build, size, isolation/privacy checks) — it needs a machine with the Flutter SDK.
