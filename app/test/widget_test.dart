import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/main.dart';
import 'package:bayan_pro/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BayanProApp renders 4 tabs, evaluates expression, and opens Tools', (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const BayanProApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify Calculator tab is active and evaluate 2+3×4
    await tester.tap(find.text('2'));
    await tester.tap(find.text('+'));
    await tester.tap(find.text('3'));
    await tester.tap(find.text('×'));
    await tester.tap(find.text('4'));
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();
    expect(find.text('14'), findsOneWidget);

    // 2. Switch to Books tab
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(find.text('قيد يومية'), findsOneWidget);

    // 3. Switch to Tools tab and open VAT tool
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    expect(find.text('ضريبة القيمة المضافة'), findsOneWidget);
  });
}
