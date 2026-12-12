import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

void main() {
  test('buildDocumentJournalLines generates balanced sale + COGS entries', () {
    final lines = buildDocumentJournalLines(
      docType: 'sale',
      netExclTax: 1000,
      taxAmount: 150,
      partyGlCode: '1100',
      cogsCost: 600,
    );
    final books = AccountingBooks();
    books.postEntry(date: '2026-12-12', desc: 'Sale #1', lines: lines);
    expect(books.entries.length, 1);
    final t = books.tally();
    expect(t['1100']![0], Decimal.fromInt(1150));
    expect(t['4010']![1], Decimal.fromInt(1000));
    expect(t['2300']![1], Decimal.fromInt(150));
    expect(t['5010']![0], Decimal.fromInt(600));
    expect(t['1200']![1], Decimal.fromInt(600));
  });

  test('buildDocumentJournalLines handles purchase, returns, and notes', () {
    for (final docType in [
      'purchase',
      'sale_return',
      'purchase_return',
      'credit_note',
      'debit_note'
    ]) {
      final lines = buildDocumentJournalLines(
        docType: docType,
        netExclTax: 500,
        taxAmount: 75,
        partyGlCode: docType.contains('purchase') ? '2010' : '1100',
        cogsCost: docType == 'sale_return' ? 300 : 0,
        usesInventory: true,
      );
      final books = AccountingBooks();
      books.postEntry(date: '2026-12-12', desc: docType, lines: lines);
      expect(books.entries.length, 1);
    }
  });

  test('buildVoucherJournalLines handles receipt and payment vouchers', () {
    final books = AccountingBooks();
    books.postEntry(
      date: '2026-12-12',
      desc: 'Receipt',
      lines: buildVoucherJournalLines(
        kind: 'receipt',
        amount: 400,
        cashOrBankCode: '1010',
        partyGlCode: '1100',
      ),
    );
    books.postEntry(
      date: '2026-12-12',
      desc: 'Payment',
      lines: buildVoucherJournalLines(
        kind: 'payment',
        amount: 250,
        cashOrBankCode: '1020',
        partyGlCode: '2010',
      ),
    );
    expect(books.entries.length, 2);
  });

  test('computeWeightedAvgCost calculates perpetual moving average', () {
    final avg = computeWeightedAvgCost(
      currentQty: 10,
      currentCost: 50,
      addedQty: 10,
      addedUnitCost: 70,
    );
    expect(avg, 60.0);
  });
}
