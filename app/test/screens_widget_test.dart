import 'dart:convert';

import 'package:bayan_core/bayan_core.dart';
import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/data/bayan_pro_importer.dart';
import 'package:bayan_pro/providers/app_providers.dart';
import 'package:bayan_pro/screens/assets_and_budgets_screen.dart';
import 'package:bayan_pro/screens/bank_reconcile_screen.dart';
import 'package:bayan_pro/screens/books_screen.dart';
import 'package:bayan_pro/screens/business_screen.dart';
import 'package:bayan_pro/screens/dashboard_screen.dart';
import 'package:bayan_pro/screens/exports_hub_screen.dart';
import 'package:bayan_pro/screens/governance_screen.dart';
import 'package:bayan_pro/screens/inventory_manager_screen.dart';
import 'package:bayan_pro/screens/parties_screen.dart';
import 'package:bayan_pro/screens/payroll_screen.dart';
import 'package:bayan_pro/screens/pos_screen.dart';
import 'package:bayan_pro/screens/settings_screen.dart';
import 'package:bayan_pro/screens/smart_ai_screen.dart';
import 'package:bayan_pro/screens/tax_returns_screen.dart';
import 'package:bayan_pro/screens/vouchers_screen.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapScreen(AppDatabase db, Widget child) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  testWidgets('All ERP hubs and screens render cleanly without overflow or errors', (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final screens = <Widget>[
      const BooksHubScreen(),
      const BusinessHubScreen(),
      const PartiesScreen(),
      const VouchersScreen(),
      const InventoryManagerScreen(),
      const FiscalPeriodsScreen(),
      const AuditAndUsersScreen(),
      const BankReconciliationScreen(),
      const TaxReturnsScreen(),
      const FixedAssetsScreen(),
      const BudgetsScreen(),
      const RecurringEntriesScreen(),
      const PayrollScreen(),
      const PosScreen(),
      const DashboardScreen(),
      const SmartAiScreen(),
      const SettingsScreen(),
    ];

    for (final screen in screens) {
      await tester.pumpWidget(_wrapScreen(db, screen));
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsWidgets);
    }
  });

  testWidgets('SettingsScreen displays Multi-Company and Encrypted Auto-Backup options', (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(_wrapScreen(db, const SettingsScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('الشركة النشطة'), findsOneWidget);
    expect(find.textContaining('النسخ الاحتياطي والترحيل'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('النسخ الاحتياطي والترحيل').first,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.textContaining('النسخ الاحتياطي والترحيل').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('نسخ احتياطي تلقائي مشفّر'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('نسخ احتياطي تلقائي مشفّر'), findsOneWidget);
    expect(find.textContaining('.bayanbak'), findsWidgets);
  });

  test('End-to-end accounting cycle + encrypted backup round-trip in isolated DB', () async {
    final sourceDb = AppDatabase.inMemory();
    final targetDb = AppDatabase.inMemory();
    addTearDown(() async {
      await sourceDb.close();
      await targetDb.close();
    });

    // 1. Seed a balanced sale entry
    await sourceDb.insertJournalEntry(
      JournalEntry(
        id: 1,
        date: '2026-12-10',
        desc: 'Credit Sale INV-2026-0001',
        lines: [
          JournalLine(code: '1100', debit: Decimal.fromInt(1150), credit: Decimal.zero),
          JournalLine(code: '4010', debit: Decimal.zero, credit: Decimal.fromInt(1000)),
          JournalLine(code: '2300', debit: Decimal.zero, credit: Decimal.fromInt(150)),
        ],
      ),
      2,
    );

    // 2. Export -> Encrypt -> Decrypt -> Import into second company DB
    final exported = await BayanProImporter.exportJsonMap(sourceDb);
    final encrypted = BackupCrypto.encryptBackup(jsonEncode(exported), 'StrongPass#2026');
    expect(BackupCrypto.isEncrypted(encrypted), isTrue);

    final decrypted = BackupCrypto.decryptBackup(encrypted, 'StrongPass#2026');
    final summary = await BayanProImporter.importJsonString(targetDb, decrypted);
    expect(summary.entries, 1);

    final restoredBooks = await targetDb.loadAccountingBooks();
    expect(restoredBooks.entries.length, 1);
    expect(restoredBooks.entries.first.desc, 'Credit Sale INV-2026-0001');
  });

  testWidgets('SmartAiScreen enforces Terms consent gate and activates local processing on accept', (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(_wrapScreen(db, const SmartAiScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('شروط استخدام المعالجة الذكية المحلية'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('موافقة وتفعيل المعالجة المحلية'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.textContaining('موافقة وتفعيل المعالجة المحلية'));
    await tester.pumpAndSettle();

    expect(find.textContaining('مؤشر الصحة المالية'), findsOneWidget);
    expect(find.textContaining('محرك معالجة محلي 100%'), findsOneWidget);
  });

  testWidgets('ExportsHubScreen displays QR Code and Barcode export controls', (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(_wrapScreen(db, const ExportsHubScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('تصدير QR Code'), findsOneWidget);
    expect(find.textContaining('تصدير باركود'), findsOneWidget);
  });
}
