import 'package:bayan_core/bayan_core.dart';
import 'package:bayan_pro/data/app_database.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppDatabase persists parties and links invoices & debts by party_id', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final pid = await db.upsertParty(
      name: 'Khartoum Supplies',
      kind: 'customer',
      phone: '+249912345678',
      accountCode: '1100',
      openingBalance: 200,
    );

    await db.addInvoice(
      partyId: pid,
      customer: 'Khartoum Supplies',
      items: const [
        ['Sugar', 2, 150],
      ],
      discVal: 0,
      discMode: '%',
      taxRate: 0,
      total: 300,
      createdAt: '2026-12-01',
    );

    await db.addDebt(
      partyId: pid,
      party: 'Khartoum Supplies',
      kind: 'collect',
      amount: 100,
      note: 'Cash receipt',
      createdAt: '2026-12-05',
    );

    final parties = (await db.loadParties()).map(Party.fromMap).toList();
    final invoices = await db.loadInvoices();
    final debts = await db.loadDebts();

    expect(parties.length, 1);
    expect(invoices.first['party_id'], pid);
    expect(debts.first['party_id'], pid);

    final st = buildPartyStatement(
      parties.first,
      invoices: invoices,
      debts: debts,
      asOf: DateTime(2026, 12, 12),
    );
    expect(st.closingBalance, Decimal.fromInt(400)); // 200 + 300 - 100
  });
}
