# Back-to-exit fix

**Problem.** The "Press back again to exit" hint was a `SnackBar` with an *Exit* action. In current Flutter, a SnackBar that has an action does not auto-dismiss, so the hint stayed on screen long after the 1.4 s window expired (the exit state was a separate timestamp), and the next back press just showed it again instead of behaving predictably.

**Fix.** `app/lib/widgets/double_back_exit.dart` — `DoubleBackExitGuard`:
- one `Timer` is the only state: armed ⇔ timer active ⇔ hint visible (default window 2 s);
- the hint is a non-interactive overlay (no SnackBar, no action button);
- it disarms immediately on any touch, on tab change (`resetKey`), when the window ends, and on dispose;
- a back press after the window only re-arms; exit happens only on a second press inside the window.

`app_router.dart` uses it for both the phone and wide layouts (the old `_lastBackPress`, `_exitApp`, `_handleBackAttempt` are removed). Tests: `app/test/double_back_exit_test.dart` (7 cases). Not run here (no Flutter SDK) — run `flutter test test/double_back_exit_test.dart`.
