import 'dart:async';

import 'package:flutter/material.dart';

/// "Press back again to exit" guard.
///
/// One [Timer] is the single source of truth: while it is active the guard is
/// *armed* and the hint is visible; when it fires (or the user does anything
/// else) both the armed state and the hint disappear together. A later back
/// press therefore always starts a fresh two-step exit instead of exiting from
/// a stale state, and the hint can never outlive the window it announces.
///
/// The hint is a non-interactive overlay (not a SnackBar): SnackBars that carry
/// an action stay on screen until dismissed in recent Flutter versions, which
/// is what made the old hint linger after the user changed their mind.
///
/// The guard disarms when: the window elapses, the user touches the screen,
/// [resetKey] changes (e.g. another tab was selected), or the widget is
/// disposed.
class DoubleBackExitGuard extends StatefulWidget {
  const DoubleBackExitGuard({
    super.key,
    required this.child,
    required this.message,
    required this.onExit,
    this.resetKey,
    this.window = const Duration(seconds: 2),
    this.bottomOffset = 88,
  });

  final Widget child;
  final String message;
  final VoidCallback onExit;

  /// Disarm whenever this value changes (typically the selected tab index).
  final Object? resetKey;

  /// How long the second back press is accepted, and how long the hint shows.
  final Duration window;

  /// Distance of the hint above the bottom edge (keep it clear of a nav bar).
  final double bottomOffset;

  @override
  State<DoubleBackExitGuard> createState() => _DoubleBackExitGuardState();
}

class _DoubleBackExitGuardState extends State<DoubleBackExitGuard> {
  Timer? _timer;
  OverlayEntry? _hint;

  bool get _armed => _timer?.isActive ?? false;

  @override
  void didUpdateWidget(covariant DoubleBackExitGuard old) {
    super.didUpdateWidget(old);
    if (old.resetKey != widget.resetKey) _disarm();
  }

  @override
  void dispose() {
    _disarm();
    super.dispose();
  }

  void _arm() {
    _disarm();
    _timer = Timer(widget.window, _disarm);
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        left: 24,
        right: 24,
        bottom: MediaQuery.viewPaddingOf(ctx).bottom + widget.bottomOffset,
        child: IgnorePointer(
          child: Center(child: _Hint(message: widget.message)),
        ),
      ),
    );
    _hint = entry;
    overlay.insert(entry);
  }

  void _disarm() {
    _timer?.cancel();
    _timer = null;
    final entry = _hint;
    _hint = null;
    if (entry != null) {
      try {
        entry.remove();
        entry.dispose();
      } catch (_) {
        // The overlay is already gone (app shutting down); nothing to clean.
      }
    }
  }

  void _onBack() {
    if (_armed) {
      _disarm();
      widget.onExit();
    } else {
      _arm();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _onBack();
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          if (_armed) _disarm();
        },
        child: widget.child,
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      builder: (_, v, child) => Opacity(opacity: v, child: child),
      child: Semantics(
        liveRegion: true,
        child: Material(
          color: scheme.inverseSurface,
          elevation: 4,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onInverseSurface, fontSize: 14),
            ),
          ),
        ),
      ),
    );
  }
}
