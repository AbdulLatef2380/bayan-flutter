import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

void main() {
  test('Fixed asset monthly depreciation & GL lines', () {
    const asset = FixedAsset(
      id: 1,
      name: 'Delivery Van',
      purchaseDate: '2026-01-01',
      cost: 13000,
      salvageValue: 1000,
      usefulLifeMonths: 60,
    );
    final dep = computeMonthlyDepreciation(asset);
    expect(dep, 200.0);
    final lines = buildDepreciationEntryLines(dep);
    expect(lines.length, 2);
    expect(lines.first.code, '5130');
    expect(lines.first.debit, Decimal.fromInt(200));
    expect(lines.last.code, '1590');
    expect(lines.last.credit, Decimal.fromInt(200));
  });

  test('Budgets vs actuals detects overrun', () {
    final books = AccountingBooks();
    books.postEntry(
      entry: books.validateEntry('2026-12-05', 'Rent', [
        ['5100', 1200.0, 0.0],
        ['1010', 0.0, 1200.0],
      ]),
    );
    final res = buildBudgetVsActual(
      budgets: const [
        BudgetItem(
          id: 1,
          accountCode: '5100',
          periodName: 'Dec 2026',
          fromDate: '2026-12-01',
          toDate: '2026-12-31',
          plannedAmount: 1000,
        ),
      ],
      books: books,
    );
    expect(res.single.actualAmount, 1200.0);
    expect(res.single.isOverBudget, isTrue);
    expect(res.single.utilizationPct, 120.0);
  });

  test('Recurring next run date & Payroll GL posting', () {
    expect(computeNextRunDate('2026-01-31', 'monthly'), '2026-02-28');
    expect(computeNextRunDate('2026-01-15', 'quarterly'), '2026-04-15');

    final summary = computePayrollRun(const [
      Employee(
        id: 1,
        name: 'Ali',
        baseSalary: 2000,
        allowances: 500,
        advanceBalance: 300,
        defaultDeduction: 100,
      ),
    ]);
    expect(summary.grossPay, 2500.0);
    expect(summary.advancesDeducted, 300.0);
    expect(summary.otherDeductions, 100.0);
    expect(summary.netPay, 2100.0);

    final lines = buildPayrollJournalLines(summary: summary);
    final dr = lines.fold(Decimal.zero, (s, l) => s + l.debit);
    final cr = lines.fold(Decimal.zero, (s, l) => s + l.credit);
    expect(dr, cr);
    expect(dr, Decimal.fromInt(2500));
  });

  test('Dashboard metrics & ZATCA QR payload', () {
    final books = AccountingBooks();
    books.postEntry(
      entry: books.validateEntry('2026-12-01', 'Sale', [
        ['1010', 1150.0, 0.0],
        ['4010', 0.0, 1000.0],
        ['2300', 0.0, 150.0],
      ]),
    );
    final m = buildDashboardMetrics(
      books: books,
      invoices: const [
        {'doc_type': 'sale', 'customer': 'Acme Co', 'total': 1150.0},
      ],
    );
    expect(m.cashBalance, 1150.0);
    expect(m.totalRevenue, 1000.0);
    expect(m.topCustomers.first.name, 'Acme Co');

    final qr = buildInvoiceQrPayload(
      sellerName: 'Bayan Co',
      taxId: '1234567890',
      timestampIso: '2026-12-12T08:00:00Z',
      total: 1150,
      vatTotal: 150,
    );
    expect(qr.isNotEmpty, isTrue);
  });
}
