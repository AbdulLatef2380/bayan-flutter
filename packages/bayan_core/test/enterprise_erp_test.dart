import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

void main() {
  test('Closing entry zeroes R/X into Retained Earnings and rollover balances',
      () {
    final books = AccountingBooks();
    books.postEntry(
      entry: books.validateEntry('2026-06-01', 'Sales', [
        ['1010', 1000.0, 0.0],
        ['4010', 0.0, 1000.0],
      ]),
    );
    books.postEntry(
      entry: books.validateEntry('2026-06-15', 'Rent', [
        ['5100', 400.0, 0.0],
        ['1010', 0.0, 400.0],
      ]),
    );

    final closing = buildClosingEntryLines(
      books,
      fromDate: '2026-01-01',
      toDate: '2026-12-31',
    );
    expect(closing.netProfit, Decimal.fromInt(600));
    books.postEntry(
      entry: books.validateEntry(
        '2026-12-31',
        'Closing 2026',
        closing.lines
            .map((l) => [l.code, l.debit.toDouble(), l.credit.toDouble()])
            .toList(),
      ),
    );

    final rollover = buildOpeningRolloverLines(books, asOfDate: '2026-12-31');
    final dr = rollover.fold(Decimal.zero, (s, l) => s + l.debit);
    final cr = rollover.fold(Decimal.zero, (s, l) => s + l.credit);
    expect(dr, cr);
    expect(dr, Decimal.fromInt(600));
  });

  test(
      'Cash Flow, Equity, Comparative & Cost Center reports compute accurately',
      () {
    final books = AccountingBooks();
    books.postEntry(
      entry: books.validateEntry('2026-01-05', 'Capital', [
        ['1010', 5000.0, 0.0],
        ['3010', 0.0, 5000.0],
      ]),
    );
    books.postEntry(
      entry: JournalEntry(
        id: books.seq,
        date: '2026-02-10',
        desc: 'Project A Sale',
        lines: [
          JournalLine(
              code: '1010',
              debit: Decimal.fromInt(800),
              credit: Decimal.zero,
              costCenter: 'ProjA'),
          JournalLine(
              code: '4010',
              debit: Decimal.zero,
              credit: Decimal.fromInt(800),
              costCenter: 'ProjA'),
        ],
      ),
    );
    books.postEntry(
      entry: JournalEntry(
        id: books.seq,
        date: '2026-02-12',
        desc: 'Project A Expense',
        lines: [
          JournalLine(
              code: '5100',
              debit: Decimal.fromInt(300),
              credit: Decimal.zero,
              costCenter: 'ProjA'),
          JournalLine(
              code: '1010',
              debit: Decimal.zero,
              credit: Decimal.fromInt(300),
              costCenter: 'ProjA'),
        ],
      ),
    );

    final cf = buildCashFlowStatement(books,
        fromDate: '2026-01-01', toDate: '2026-12-31');
    expect(cf.operatingCashFlow, Decimal.fromInt(500));
    expect(cf.financingCashFlow, Decimal.fromInt(5000));
    expect(cf.closingCash, Decimal.fromInt(5500));

    final eq = buildEquityStatement(books,
        fromDate: '2026-01-01', toDate: '2026-12-31');
    expect(eq.closingEquity, Decimal.fromInt(5500));

    final cc = buildCostCenterReport(books,
        fromDate: '2026-01-01', toDate: '2026-12-31');
    expect(cc.single.costCenter, 'ProjA');
    expect(cc.single.netProfit, Decimal.fromInt(500));
  });

  test('Bank reconciliation, FX settlement gain/loss, and VAT/Zakat return',
      () {
    final books = AccountingBooks();
    books.postEntry(
      entry: books.validateEntry('2026-12-01', 'Bank deposit', [
        ['1020', 1000.0, 0.0],
        ['4010', 0.0, 1000.0],
      ]),
    );

    final recon = reconcileBankStatement(
      statementLines: const [
        BankStatementLine(
            id: 1,
            stmtDate: '2026-12-02',
            description: 'Deposit',
            amount: 1000,
            direction: 'in'),
        BankStatementLine(
            id: 2,
            stmtDate: '2026-12-03',
            description: 'Bank Fee',
            amount: 25,
            direction: 'out'),
      ],
      books: books,
    );
    expect(recon.matched.length, 1);
    expect(recon.unmatchedBankLines.length, 1);
    expect(recon.difference, closeTo(-25.0, 0.01));

    final fxLines = buildFxSettlementLines(
      foreignAmount: 100,
      bookingRate: 600,
      settlementRate: 620,
      isReceivable: true,
      cashOrBankCode: '1020',
      partyGlCode: '1100',
      currency: 'USD',
    );
    final fxDr = fxLines.fold(Decimal.zero, (s, l) => s + l.debit);
    final fxCr = fxLines.fold(Decimal.zero, (s, l) => s + l.credit);
    expect(fxDr, fxCr);
    expect(
        fxLines
            .any((l) => l.code == '4150' && l.credit == Decimal.fromInt(2000)),
        isTrue);

    final tax = buildTaxAndZakatReturn(
      invoices: const [
        {
          'doc_type': 'sale',
          'tax_category': 'standard',
          'tax_rate': 15.0,
          'total': 1150.0,
          'created_at': '2026-12-05'
        },
        {
          'doc_type': 'purchase',
          'tax_category': 'standard',
          'tax_rate': 15.0,
          'total': 575.0,
          'created_at': '2026-12-06'
        },
        {
          'doc_type': 'sale',
          'tax_category': 'zero_rated',
          'tax_rate': 0.0,
          'total': 300.0,
          'created_at': '2026-12-07'
        },
      ],
      books: books,
      fromDate: '2026-12-01',
      toDate: '2026-12-31',
    );
    expect(tax.outputVat, closeTo(150.0, 0.01));
    expect(tax.inputVat, closeTo(75.0, 0.01));
    expect(tax.netVatDue, closeTo(75.0, 0.01));
    expect(tax.zeroRatedSales, closeTo(300.0, 0.01));
    expect(tax.zakatDue, closeTo(25.0, 0.01)); // 2.5% of 1000 Cash/Bank
  });
}
