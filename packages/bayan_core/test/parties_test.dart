import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

void main() {
  test(
      'buildPartyStatement computes running balance and aging buckets for customer',
      () {
    final party = Party(
      id: 1,
      name: 'Al-Nile Trading',
      kind: 'customer',
      accountCode: '1100',
      openingBalance: Decimal.fromInt(500),
      createdAt: '2026-01-01',
    );

    final invoices = [
      {
        'id': 10,
        'party_id': 1,
        'customer': 'Al-Nile Trading',
        'total': 1000.0,
        'created_at': '2026-03-01',
      },
      {
        'id': 11,
        'party_id': 1,
        'customer': 'Al-Nile Trading',
        'total': 400.0,
        'created_at': '2026-05-10',
      },
    ];

    final debts = [
      {
        'id': 20,
        'party_id': 1,
        'party': 'Al-Nile Trading',
        'kind': 'collect',
        'amount': 700.0,
        'note': 'Bank transfer',
        'created_at': '2026-05-15',
      },
    ];

    final st = buildPartyStatement(
      party,
      invoices: invoices,
      debts: debts,
      asOf: DateTime(2026, 5, 25),
    );

    expect(st.closingBalance, Decimal.fromInt(1200));
    expect(st.movements.length, 4);
    expect(st.aging.totalOpen, Decimal.fromInt(1200));
    // 500 opening settled first + 200 of inv#10 -> 800 remains in 61-90 days, 400 in 0-30 days
    expect(st.aging.current0to30, Decimal.fromInt(400));
    expect(st.aging.days61to90, Decimal.fromInt(800));
  });

  test('reconcilePartiesWithGl compares subledger with 1100 AR and 2010 AP',
      () {
    final books = AccountingBooks();
    books.postEntry(
      date: '2026-05-01',
      desc: 'Credit sale',
      lines: [
        JournalLine(
            code: '1100', debit: Decimal.fromInt(1000), credit: Decimal.zero),
        JournalLine(
            code: '4010', debit: Decimal.zero, credit: Decimal.fromInt(1000)),
      ],
    );

    final parties = [
      const Party(
          id: 1, name: 'Customer A', kind: 'customer', accountCode: '1100'),
    ];
    final invoices = [
      {
        'id': 1,
        'party_id': 1,
        'customer': 'Customer A',
        'total': 1000.0,
        'created_at': '2026-05-01'
      },
    ];

    final rec = reconcilePartiesWithGl(
      parties: parties,
      invoices: invoices,
      debts: const [],
      books: books,
    );

    expect(rec.subledgerReceivables, Decimal.fromInt(1000));
    expect(rec.glReceivables, Decimal.fromInt(1000));
    expect(rec.arDiff, Decimal.zero);
  });
}
