import 'package:bayan_pro/widgets/double_back_exit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _msg = 'Press back again to exit';

void main() {
  late int exits;
  late ValueNotifier<int> tab;

  Future<void> pumpGuard(WidgetTester tester) async {
    exits = 0;
    tab = ValueNotifier(0);
    await tester.pumpWidget(MaterialApp(
      home: ValueListenableBuilder<int>(
        valueListenable: tab,
        builder: (_, i, __) => DoubleBackExitGuard(
          message: _msg,
          resetKey: i,
          onExit: () => exits++,
          child: const Scaffold(body: Center(child: Text('home'))),
        ),
      ),
    ));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
  }

  testWidgets('first back shows the hint and does not exit', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    expect(find.text(_msg), findsOneWidget);
    expect(exits, 0);
  });

  testWidgets('second back inside the window exits and clears the hint', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await back(tester);
    expect(exits, 1);
    expect(find.text(_msg), findsNothing);
  });

  testWidgets('the hint disappears by itself when the window elapses', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(_msg), findsNothing);
  });

  testWidgets('back after the window restarts the two-step exit (no stale exit)', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    await tester.pump(const Duration(seconds: 3));
    await back(tester);
    expect(exits, 0, reason: 'a late back press must only re-arm');
    expect(find.text(_msg), findsOneWidget);
    await back(tester);
    expect(exits, 1);
  });

  testWidgets('touching the screen cancels the pending exit and hides the hint', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    await tester.tap(find.text('home'));
    await tester.pump();
    expect(find.text(_msg), findsNothing);
    await back(tester);
    expect(exits, 0);
    expect(find.text(_msg), findsOneWidget);
  });

  testWidgets('changing the tab (resetKey) cancels the pending exit', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    tab.value = 1;
    await tester.pumpAndSettle();
    expect(find.text(_msg), findsNothing);
    await back(tester);
    expect(exits, 0);
  });

  testWidgets('the hint never blocks touches', (tester) async {
    await pumpGuard(tester);
    await back(tester);
    expect(find.byType(IgnorePointer), findsWidgets);
  });
}
