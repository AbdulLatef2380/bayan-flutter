import 'package:decimal/decimal.dart';

import 'accounting_books.dart';

class Party {
  final int id;
  final String name;
  final String kind; // 'customer' | 'supplier' | 'both'
  final String phone;
  final String email;
  final String taxId;
  final String address;
  final String accountCode; // e.g. '1100' (AR) or '2010' (AP)
  final Decimal? _openingBalance;
  Decimal get openingBalance => _openingBalance ?? Decimal.zero;
  final String notes;
  final String createdAt;

  const Party({
    required this.id,
    required this.name,
    required this.kind,
    this.phone = '',
    this.email = '',
    this.taxId = '',
    this.address = '',
    this.accountCode = '1100',
    Decimal? openingBalance,
    this.notes = '',
    this.createdAt = '',
  }) : _openingBalance = openingBalance;

  factory Party.fromMap(Map<String, dynamic> m) {
    final kind = (m['kind'] ?? 'customer').toString();
    final defaultAcct = kind == 'supplier' ? '2010' : '1100';
    return Party(
      id: (m['id'] as num?)?.toInt() ?? 0,
      name: (m['name'] ?? '').toString(),
      kind: kind,
      phone: (m['phone'] ?? '').toString(),
      email: (m['email'] ?? '').toString(),
      taxId: (m['tax_id'] ?? '').toString(),
      address: (m['address'] ?? '').toString(),
      accountCode: (m['account_code'] ?? defaultAcct).toString(),
      openingBalance:
          Decimal.tryParse((m['opening_balance'] ?? 0).toString()) ??
              Decimal.zero,
      notes: (m['notes'] ?? '').toString(),
      createdAt: (m['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'kind': kind,
        'phone': phone,
        'email': email,
        'tax_id': taxId,
        'address': address,
        'account_code': accountCode,
        'opening_balance': openingBalance.toDouble(),
        'notes': notes,
        'created_at': createdAt,
      };
}

class PartyMovement {
  final String date;
  final String refType; // 'opening' | 'invoice' | 'debt'
  final int refId;
  final String description;
  final Decimal debit;
  final Decimal credit;
  final Decimal runningBalance;

  const PartyMovement({
    required this.date,
    required this.refType,
    required this.refId,
    required this.description,
    required this.debit,
    required this.credit,
    required this.runningBalance,
  });
}

class PartyAging {
  final Decimal current0to30;
  final Decimal days31to60;
  final Decimal days61to90;
  final Decimal days90Plus;
  final Decimal totalOpen;

  const PartyAging({
    required this.current0to30,
    required this.days31to60,
    required this.days61to90,
    required this.days90Plus,
    required this.totalOpen,
  });
}

class PartyStatement {
  final Party party;
  final List<PartyMovement> movements;
  final Decimal totalDebit;
  final Decimal totalCredit;
  final Decimal
      closingBalance; // >0 means customer owes us (for customer) or we owe supplier (for supplier)
  final PartyAging aging;

  const PartyStatement({
    required this.party,
    required this.movements,
    required this.totalDebit,
    required this.totalCredit,
    required this.closingBalance,
    required this.aging,
  });
}

class PartyGlReconciliation {
  final Decimal subledgerReceivables;
  final Decimal glReceivables;
  final Decimal subledgerPayables;
  final Decimal glPayables;

  const PartyGlReconciliation({
    required this.subledgerReceivables,
    required this.glReceivables,
    required this.subledgerPayables,
    required this.glPayables,
  });

  Decimal get arDiff => subledgerReceivables - glReceivables;
  Decimal get apDiff => subledgerPayables - glPayables;
}

bool _matchesParty(Party party, int? linkedPartyId, String textName) {
  if (linkedPartyId != null && linkedPartyId > 0) {
    return linkedPartyId == party.id;
  }
  return textName.trim().toLowerCase() == party.name.trim().toLowerCase();
}

String _isoDateOnly(String raw) {
  if (raw.length >= 10) return raw.substring(0, 10);
  return raw;
}

PartyStatement buildPartyStatement(
  Party party, {
  List<Map<String, dynamic>> invoices = const [],
  List<Map<String, dynamic>> debts = const [],
  List<Map<String, dynamic>> vouchers = const [],
  DateTime? asOf,
}) {
  final refDate = asOf ?? DateTime.now();
  final rawEvents = <({
    String date,
    String refType,
    int refId,
    String desc,
    Decimal dr,
    Decimal cr
  })>[];

  final isSupplier = party.kind == 'supplier';
  if (party.openingBalance != Decimal.zero) {
    final openAbs = party.openingBalance.abs();
    final dr = isSupplier
        ? (party.openingBalance < Decimal.zero ? openAbs : Decimal.zero)
        : (party.openingBalance > Decimal.zero ? openAbs : Decimal.zero);
    final cr = isSupplier
        ? (party.openingBalance > Decimal.zero ? openAbs : Decimal.zero)
        : (party.openingBalance < Decimal.zero ? openAbs : Decimal.zero);
    rawEvents.add((
      date: _isoDateOnly(party.createdAt).isEmpty
          ? '0000-01-01'
          : _isoDateOnly(party.createdAt),
      refType: 'opening',
      refId: party.id,
      desc: 'Opening balance',
      dr: dr,
      cr: cr,
    ));
  }

  for (final inv in invoices) {
    final pid = (inv['party_id'] as num?)?.toInt();
    final cust = (inv['customer'] ?? '').toString();
    if (!_matchesParty(party, pid, cust)) continue;
    final tot =
        Decimal.tryParse((inv['total'] ?? 0).toString()) ?? Decimal.zero;
    if (tot <= Decimal.zero) continue;
    final docType = (inv['doc_type'] ?? 'sale').toString();
    final payMode = (inv['pay_mode'] ?? 'credit').toString();
    final date = _isoDateOnly((inv['created_at'] ?? '').toString());
    final invId = (inv['id'] as num?)?.toInt() ?? 0;

    final isCreditSide = docType == 'purchase' ||
        docType == 'sale_return' ||
        docType == 'credit_note';
    rawEvents.add((
      date: date,
      refType: 'invoice',
      refId: invId,
      desc: '${docType.toUpperCase()} #$invId',
      dr: isCreditSide ? Decimal.zero : tot,
      cr: isCreditSide ? tot : Decimal.zero,
    ));
    if (payMode == 'cash' || payMode == 'bank') {
      rawEvents.add((
        date: date,
        refType: 'settlement',
        refId: invId,
        desc: '${payMode.toUpperCase()} #$invId',
        dr: isCreditSide ? tot : Decimal.zero,
        cr: isCreditSide ? Decimal.zero : tot,
      ));
    }
  }

  for (final v in vouchers) {
    final pid = (v['party_id'] as num?)?.toInt();
    final pname = (v['party_name'] ?? '').toString();
    if (!_matchesParty(party, pid, pname)) continue;
    final amt = Decimal.tryParse((v['amount'] ?? 0).toString()) ?? Decimal.zero;
    if (amt <= Decimal.zero) continue;
    final kind = (v['kind'] ?? 'receipt').toString();
    final isPayment = kind == 'payment';
    final note = (v['note'] ?? '').toString();
    rawEvents.add((
      date: _isoDateOnly((v['created_at'] ?? '').toString()),
      refType: 'voucher',
      refId: (v['id'] as num?)?.toInt() ?? 0,
      desc:
          '${isPayment ? 'Payment Voucher' : 'Receipt Voucher'} #${v['id'] ?? ''}${note.isEmpty ? '' : ' · $note'}',
      dr: isPayment ? amt : Decimal.zero,
      cr: isPayment ? Decimal.zero : amt,
    ));
  }

  for (final d in debts) {
    final pid = (d['party_id'] as num?)?.toInt();
    final pname = (d['party'] ?? '').toString();
    if (!_matchesParty(party, pid, pname)) continue;
    final amt = Decimal.tryParse((d['amount'] ?? 0).toString()) ?? Decimal.zero;
    if (amt <= Decimal.zero) continue;
    final kind = (d['kind'] ?? '').toString().toLowerCase();
    // Receivable/pay increases debit; collect/payable increases credit
    final isDebit = kind == 'receivable' || kind == 'pay' || kind == 'owed';
    rawEvents.add((
      date: _isoDateOnly((d['created_at'] ?? '').toString()),
      refType: 'debt',
      refId: (d['id'] as num?)?.toInt() ?? 0,
      desc:
          '${kind.toUpperCase()}${(d['note'] ?? '').toString().isEmpty ? '' : ' · ${d['note']}'}',
      dr: isDebit ? amt : Decimal.zero,
      cr: isDebit ? Decimal.zero : amt,
    ));
  }

  rawEvents.sort((a, b) => a.date.compareTo(b.date));

  Decimal running = Decimal.zero;
  Decimal totDr = Decimal.zero;
  Decimal totCr = Decimal.zero;
  final movements = <PartyMovement>[];

  // For aging (FIFO settlement of charges by payments)
  final charges = <({String date, Decimal rem})>[];
  Decimal totalSettlements = Decimal.zero;

  for (final ev in rawEvents) {
    totDr += ev.dr;
    totCr += ev.cr;
    running += isSupplier ? (ev.cr - ev.dr) : (ev.dr - ev.cr);

    final chargeAmt = isSupplier ? ev.cr : ev.dr;
    final settleAmt = isSupplier ? ev.dr : ev.cr;
    if (chargeAmt > Decimal.zero) {
      charges.add((date: ev.date, rem: chargeAmt));
    }
    if (settleAmt > Decimal.zero) {
      totalSettlements += settleAmt;
    }

    movements.add(
      PartyMovement(
        date: ev.date,
        refType: ev.refType,
        refId: ev.refId,
        description: ev.desc,
        debit: ev.dr,
        credit: ev.cr,
        runningBalance: running,
      ),
    );
  }

  Decimal b0 = Decimal.zero;
  Decimal b31 = Decimal.zero;
  Decimal b61 = Decimal.zero;
  Decimal b90 = Decimal.zero;
  Decimal remSettle = totalSettlements;

  for (final ch in charges) {
    var open = ch.rem;
    if (remSettle > Decimal.zero) {
      final applied = remSettle >= open ? open : remSettle;
      open -= applied;
      remSettle -= applied;
    }
    if (open <= Decimal.zero) continue;

    final parsed = DateTime.tryParse(ch.date);
    final ageDays = parsed == null ? 0 : refDate.difference(parsed).inDays;
    if (ageDays <= 30) {
      b0 += open;
    } else if (ageDays <= 60) {
      b31 += open;
    } else if (ageDays <= 90) {
      b61 += open;
    } else {
      b90 += open;
    }
  }

  return PartyStatement(
    party: party,
    movements: movements,
    totalDebit: totDr,
    totalCredit: totCr,
    closingBalance: running,
    aging: PartyAging(
      current0to30: b0,
      days31to60: b31,
      days61to90: b61,
      days90Plus: b90,
      totalOpen: b0 + b31 + b61 + b90,
    ),
  );
}

PartyGlReconciliation reconcilePartiesWithGl({
  required List<Party> parties,
  required List<Map<String, dynamic>> invoices,
  required List<Map<String, dynamic>> debts,
  List<Map<String, dynamic>> vouchers = const [],
  required AccountingBooks books,
}) {
  Decimal subAr = Decimal.zero;
  Decimal subAp = Decimal.zero;

  for (final p in parties) {
    final st = buildPartyStatement(p,
        invoices: invoices, debts: debts, vouchers: vouchers);
    if (p.kind == 'supplier') {
      subAp += st.closingBalance;
    } else {
      subAr += st.closingBalance;
    }
  }

  final t = books.tally();
  final arPair = t['1100'];
  final apPair = t['2010'];
  final glAr = arPair == null ? Decimal.zero : (arPair[0] - arPair[1]);
  final glAp = apPair == null ? Decimal.zero : (apPair[1] - apPair[0]);

  return PartyGlReconciliation(
    subledgerReceivables: subAr,
    glReceivables: glAr,
    subledgerPayables: subAp,
    glPayables: glAp,
  );
}
