import 'package:decimal/decimal.dart';

import 'accounting_books.dart';

const List<String> documentTypes = [
  'sale',
  'purchase',
  'sale_return',
  'purchase_return',
  'credit_note',
  'debit_note',
];

class InventoryItem {
  final int id;
  final String sku;
  final String name;
  final String unit;
  final double costPrice;
  final double salePrice;
  final double qtyOnHand;
  final double minStock;
  final String createdAt;

  const InventoryItem({
    required this.id,
    required this.sku,
    required this.name,
    this.unit = 'pcs',
    required this.costPrice,
    double? salePrice,
    double? sellPrice,
    required this.qtyOnHand,
    this.minStock = 0,
    this.createdAt = '',
  }) : salePrice = salePrice ?? sellPrice ?? 0;

  bool get isLowStock => minStock > 0 && qtyOnHand <= minStock;
  double get sellPrice => salePrice;

  factory InventoryItem.fromMap(Map<String, dynamic> m) => InventoryItem(
        id: (m['id'] as num?)?.toInt() ?? 0,
        sku: (m['sku'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        unit: (m['unit'] ?? 'pcs').toString(),
        costPrice: ((m['cost_price'] as num?) ?? 0).toDouble(),
        salePrice: ((m['sale_price'] as num?) ?? 0).toDouble(),
        qtyOnHand: ((m['qty_on_hand'] as num?) ?? 0).toDouble(),
        minStock: ((m['min_stock'] as num?) ?? 0).toDouble(),
        createdAt: (m['created_at'] ?? '').toString(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'sku': sku,
        'name': name,
        'unit': unit,
        'cost_price': costPrice,
        'sale_price': salePrice,
        'qty_on_hand': qtyOnHand,
        'min_stock': minStock,
        'created_at': createdAt,
      };
}

class StockMovement {
  final int id;
  final int itemId;
  final String docType;
  final int docId;
  final double qtyDelta;
  final double unitCost;
  final double totalCost;
  final String note;
  final String createdAt;

  const StockMovement({
    required this.id,
    required this.itemId,
    required this.docType,
    required this.docId,
    required this.qtyDelta,
    required this.unitCost,
    required this.totalCost,
    this.note = '',
    this.createdAt = '',
  });

  factory StockMovement.fromMap(Map<String, dynamic> m) => StockMovement(
        id: (m['id'] as num?)?.toInt() ?? 0,
        itemId: (m['item_id'] as num?)?.toInt() ?? 0,
        docType: (m['doc_type'] ?? '').toString(),
        docId: (m['doc_id'] as num?)?.toInt() ?? 0,
        qtyDelta: ((m['qty_delta'] as num?) ?? 0).toDouble(),
        unitCost: ((m['unit_cost'] as num?) ?? 0).toDouble(),
        totalCost: ((m['total_cost'] as num?) ?? 0).toDouble(),
        note: (m['note'] ?? '').toString(),
        createdAt: (m['created_at'] ?? '').toString(),
      );
}

Decimal _dec2(double v) => Decimal.parse(v.toStringAsFixed(2));

/// Computes new weighted average cost when purchasing [addedQty] at [addedUnitCost].
double computeWeightedAvgCost({
  required double currentQty,
  required double currentCost,
  required double addedQty,
  required double addedUnitCost,
}) {
  if (addedQty <= 0) return currentCost;
  final safeOldQty = currentQty < 0 ? 0.0 : currentQty;
  final newQty = safeOldQty + addedQty;
  if (newQty <= 0) return addedUnitCost;
  return ((safeOldQty * currentCost) + (addedQty * addedUnitCost)) / newQty;
}

/// Builds balanced GL journal lines for a commercial document and optional COGS.
List<JournalLine> buildDocumentJournalLines({
  required String docType,
  required double netExclTax,
  required double taxAmount,
  required String
      partyGlCode, // e.g. '1100' (AR), '2010' (AP), '1010' (Cash), '1020' (Bank)
  double cogsCost = 0,
  bool usesInventory = false,
}) {
  final total = netExclTax + taxAmount;
  if (total <= 0 && cogsCost <= 0) return const [];

  final dNet = _dec2(netExclTax);
  final dTax = _dec2(taxAmount);
  final dTot = dNet + dTax;
  final lines = <JournalLine>[];

  switch (docType) {
    case 'purchase':
      final debitCode = usesInventory ? '1200' : '5010';
      if (dNet > Decimal.zero) {
        lines.add(
            JournalLine(code: debitCode, debit: dNet, credit: Decimal.zero));
      }
      if (dTax > Decimal.zero) {
        lines.add(JournalLine(code: '2300', debit: dTax, credit: Decimal.zero));
      }
      lines.add(
          JournalLine(code: partyGlCode, debit: Decimal.zero, credit: dTot));
      break;

    case 'sale_return':
    case 'credit_note':
      final revCode = docType == 'sale_return' ? '4020' : '4010';
      if (dNet > Decimal.zero) {
        lines
            .add(JournalLine(code: revCode, debit: dNet, credit: Decimal.zero));
      }
      if (dTax > Decimal.zero) {
        lines.add(JournalLine(code: '2300', debit: dTax, credit: Decimal.zero));
      }
      lines.add(
          JournalLine(code: partyGlCode, debit: Decimal.zero, credit: dTot));
      if (cogsCost > 0) {
        final dCogs = _dec2(cogsCost);
        lines
            .add(JournalLine(code: '1200', debit: dCogs, credit: Decimal.zero));
        lines
            .add(JournalLine(code: '5010', debit: Decimal.zero, credit: dCogs));
      }
      break;

    case 'purchase_return':
      final creditCode = usesInventory ? '1200' : '5010';
      lines.add(
          JournalLine(code: partyGlCode, debit: dTot, credit: Decimal.zero));
      if (dNet > Decimal.zero) {
        lines.add(
            JournalLine(code: creditCode, debit: Decimal.zero, credit: dNet));
      }
      if (dTax > Decimal.zero) {
        lines.add(JournalLine(code: '2300', debit: Decimal.zero, credit: dTax));
      }
      break;

    case 'debit_note':
      lines.add(
          JournalLine(code: partyGlCode, debit: dTot, credit: Decimal.zero));
      if (dNet > Decimal.zero) {
        lines.add(JournalLine(code: '4100', debit: Decimal.zero, credit: dNet));
      }
      if (dTax > Decimal.zero) {
        lines.add(JournalLine(code: '2300', debit: Decimal.zero, credit: dTax));
      }
      break;

    case 'sale':
    default:
      lines.add(
          JournalLine(code: partyGlCode, debit: dTot, credit: Decimal.zero));
      if (dNet > Decimal.zero) {
        lines.add(JournalLine(code: '4010', debit: Decimal.zero, credit: dNet));
      }
      if (dTax > Decimal.zero) {
        lines.add(JournalLine(code: '2300', debit: Decimal.zero, credit: dTax));
      }
      if (cogsCost > 0) {
        final dCogs = _dec2(cogsCost);
        lines
            .add(JournalLine(code: '5010', debit: dCogs, credit: Decimal.zero));
        lines
            .add(JournalLine(code: '1200', debit: Decimal.zero, credit: dCogs));
      }
      break;
  }
  return lines;
}

/// Builds balanced GL journal lines for Receipt ('receipt') or Payment ('payment') vouchers.
List<JournalLine> buildVoucherJournalLines({
  required String kind, // 'receipt' | 'payment'
  required double amount,
  required String cashOrBankCode, // '1010' or '1020'
  required String partyGlCode, // '1100' or '2010'
}) {
  if (amount <= 0) return const [];
  final dAmt = _dec2(amount);
  if (kind == 'payment') {
    return [
      JournalLine(code: partyGlCode, debit: dAmt, credit: Decimal.zero),
      JournalLine(code: cashOrBankCode, debit: Decimal.zero, credit: dAmt),
    ];
  }
  return [
    JournalLine(code: cashOrBankCode, debit: dAmt, credit: Decimal.zero),
    JournalLine(code: partyGlCode, debit: Decimal.zero, credit: dAmt),
  ];
}

/// Builds balanced GL adjustment lines for physical stocktake variance.
List<JournalLine> buildStockAdjustmentLines({
  required double qtyDelta,
  required double unitCost,
}) {
  final value = (qtyDelta.abs() * unitCost);
  if (value <= 0) return const [];
  final dVal = _dec2(value);
  if (qtyDelta > 0) {
    // Surplus found during stocktake
    return [
      JournalLine(code: '1200', debit: dVal, credit: Decimal.zero),
      JournalLine(code: '4100', debit: Decimal.zero, credit: dVal),
    ];
  }
  // Shrinkage / shortage
  return [
    JournalLine(code: '5150', debit: dVal, credit: Decimal.zero),
    JournalLine(code: '1200', debit: Decimal.zero, credit: dVal),
  ];
}
