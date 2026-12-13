import 'package:bayan_core/bayan_core.dart';
import 'package:bayan_pro/data/app_database.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'AppDatabase full ERP cycle: item -> purchase -> sale -> voucher -> statement -> stocktake',
      () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    // 1. Create party & item
    final custId = await db.upsertParty(
      name: 'Nile Trading',
      kind: 'customer',
      accountCode: '1100',
    );
    final itemId = await db.upsertItem(
      sku: 'SKU-01',
      name: 'Flour 50kg',
      unit: 'bag',
      costPrice: 100,
      salePrice: 140,
      qtyOnHand: 10,
      minStock: 5,
    );

    // 2. Purchase 10 bags @ 120 -> weighted avg cost becomes (10*100 + 10*120)/20 = 110
    await db.recordStockMovement(
      itemId: itemId,
      docType: 'purchase',
      docId: 1,
      qtyDelta: 10,
      unitCost: 120,
      note: 'Purchase #1',
    );
    var items = (await db.loadItems()).map(InventoryItem.fromMap).toList();
    expect(items.first.qtyOnHand, 20);
    expect(items.first.costPrice, closeTo(110, 0.001));

    // 3. Sale 16 bags -> remaining qty = 4 (triggers low stock <= 5)
    await db.recordStockMovement(
      itemId: itemId,
      docType: 'sale',
      docId: 2,
      qtyDelta: -16,
      unitCost: 110,
      note: 'Sale #2',
    );
    items = (await db.loadItems()).map(InventoryItem.fromMap).toList();
    expect(items.first.qtyOnHand, 4);
    expect(items.first.isLowStock, isTrue);

    // 4. Credit invoice (500) + Receipt Voucher (200) -> Party balance = 300
    await db.addInvoice(
      partyId: custId,
      customer: 'Nile Trading',
      docType: 'sale',
      payMode: 'credit',
      items: const [
        ['Flour 50kg', 5, 100],
      ],
      discVal: 0,
      discMode: '%',
      taxRate: 0,
      total: 500,
      createdAt: '2026-12-10',
    );
    await db.addVoucher(
      kind: 'receipt',
      partyId: custId,
      partyName: 'Nile Trading',
      amount: 200,
      payAccount: '1010',
      note: 'Partial payment',
      createdAt: '2026-12-11',
    );

    final party = Party.fromMap((await db.loadParties()).first);
    final invoices = await db.loadInvoices();
    final vouchers = await db.loadVouchers();
    final st = buildPartyStatement(
      party,
      invoices: invoices,
      debts: const [],
      vouchers: vouchers,
      asOf: DateTime(2026, 12, 12),
    );
    expect(st.closingBalance, Decimal.fromInt(300));

    // 5. Stocktake adjustment (+1 bag found)
    await db.recordStockMovement(
      itemId: itemId,
      docType: 'adjustment',
      qtyDelta: 1,
      unitCost: 110,
      note: 'Count variance',
    );
    final moves = await db.loadStockMovements(itemId: itemId);
    expect(moves.length, 4);
    items = (await db.loadItems()).map(InventoryItem.fromMap).toList();
    expect(items.first.qtyOnHand, 5);
  });

  test('Barcode scan history persists locally and is isolated by company', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await db.addBarcodeScanHistory(
      barcode: '890123',
      companyId: 'company-a',
    );
    await db.addBarcodeScanHistory(
      barcode: '890125',
      companyId: 'company-a',
    );
    await db.addBarcodeScanHistory(
      barcode: '890124',
      companyId: 'company-b',
    );

    final companyA = await db.loadBarcodeScanHistory(companyId: 'company-a');
    expect(companyA, hasLength(2));
    expect(companyA[0]['barcode'], '890125');
    expect(companyA[1]['barcode'], '890123');

    await db.clearBarcodeScanHistory(companyId: 'company-a');
    expect(await db.loadBarcodeScanHistory(companyId: 'company-a'), isEmpty);
    expect(await db.loadBarcodeScanHistory(companyId: 'company-b'), hasLength(1));
  });
}
