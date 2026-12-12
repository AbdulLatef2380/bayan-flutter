import 'package:bayan_core/bayan_core.dart';
import 'package:bayan_pro/data/app_database.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppDatabase persists fiscal periods, users, audit logs, bank stmt lines, tax returns & multi-currency lines', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    // 1. Default owner seeded
    final users = await db.loadUsers();
    expect(users.length, 1);
    expect(users.first['role'], 'owner');

    // 2. Add accountant & audit log
    await db.addUser(name: 'Sara', role: 'accountant');
    await db.addAuditLog(
      actorName: 'Owner',
      actorRole: 'owner',
      action: 'ADD_USER',
      entityType: 'user',
      entityId: '2',
      details: 'Sara (accountant)',
    );
    final logs = await db.loadAuditLogs();
    expect(logs.length, 1);

    // 3. Multi-currency + Cost Center journal entry
    final entry = JournalEntry(
      id: 1,
      date: '2026-12-01',
      desc: 'USD Consulting',
      currency: 'USD',
      fxRate: 600.0,
      lines: [
        JournalLine(
          code: '1020',
          debit: Decimal.fromInt(60000),
          credit: Decimal.zero,
          costCenter: 'Branch-1',
          currency: 'USD',
          fxRate: 600.0,
          foreignAmount: 100.0,
        ),
        JournalLine(
          code: '4010',
          debit: Decimal.zero,
          credit: Decimal.fromInt(60000),
          costCenter: 'Branch-1',
          currency: 'USD',
          fxRate: 600.0,
          foreignAmount: 100.0,
        ),
      ],
    );
    await db.insertJournalEntry(entry, 2);
    final books = await db.loadAccountingBooks();
    expect(books.entries.length, 1);
    expect(books.entries.first.currency, 'USD');
    expect(books.entries.first.lines.first.costCenter, 'Branch-1');

    // 4. Fiscal period create & close
    final pid = await db.createFiscalPeriod(
      name: 'FY 2026',
      startDate: '2026-01-01',
      endDate: '2026-12-31',
    );
    await db.markFiscalPeriodClosed(pid, 1);
    final periods = (await db.loadFiscalPeriods()).map(FiscalPeriod.fromMap).toList();
    expect(findClosedPeriodForDate('2026-12-05', periods), isNotNull);

    // 5. Bank statement line & reconciliation
    await db.addBankStatementLine(
      stmtDate: '2026-12-01',
      description: 'USD Wire',
      amount: 60000,
      direction: 'in',
    );
    final stmtLines = (await db.loadBankStatementLines()).map(BankStatementLine.fromMap).toList();
    final recon = reconcileBankStatement(statementLines: stmtLines, books: books);
    expect(recon.matched.length, 1);
    expect(recon.difference, 0.0);

    // 6. Save Tax & Zakat Return
    await db.saveTaxReturn(
      periodName: '2026-Q4',
      fromDate: '2026-10-01',
      toDate: '2026-12-31',
      outputVat: 150,
      inputVat: 50,
      zeroRatedSales: 0,
      exemptSales: 0,
      netVatDue: 100,
      zakatBase: 60000,
      zakatDue: 1500,
    );
    final returns = await db.loadTaxReturns();
    expect(returns.length, 1);
    expect(returns.first['net_vat_due'], 100.0);
  });
}
