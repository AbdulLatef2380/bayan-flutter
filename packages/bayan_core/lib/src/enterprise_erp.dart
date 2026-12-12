import 'package:decimal/decimal.dart';

import 'accounting_books.dart';

Decimal _d2(double v) => Decimal.parse(v.toStringAsFixed(2));

// ============================================================================
// #4 Fiscal Periods, Closing Entries & Opening Balance Rollover
// ============================================================================

class FiscalPeriod {
  final int id;
  final String name;
  final String startDate; // YYYY-MM-DD
  final String endDate; // YYYY-MM-DD
  final bool isClosed;
  final String closedAt;
  final int? closingEntryId;

  const FiscalPeriod({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.isClosed = false,
    this.closedAt = '',
    this.closingEntryId,
  });

  bool containsDate(String isoDate) =>
      isoDate.compareTo(startDate) >= 0 && isoDate.compareTo(endDate) <= 0;

  factory FiscalPeriod.fromMap(Map<String, dynamic> m) => FiscalPeriod(
        id: (m['id'] as num?)?.toInt() ?? 0,
        name: (m['name'] ?? '').toString(),
        startDate: (m['start_date'] ?? '').toString(),
        endDate: (m['end_date'] ?? '').toString(),
        isClosed:
            ((m['is_closed'] as num?) ?? 0) != 0 || m['is_closed'] == true,
        closedAt: (m['closed_at'] ?? '').toString(),
        closingEntryId: (m['closing_entry_id'] as num?)?.toInt(),
      );
}

FiscalPeriod? findClosedPeriodForDate(
    String isoDate, List<FiscalPeriod> periods) {
  for (final p in periods) {
    if (p.isClosed && p.containsDate(isoDate)) return p;
  }
  return null;
}

class ClosingResult {
  final List<JournalLine> lines;
  final Decimal totalRevenue;
  final Decimal totalExpenses;
  final Decimal netProfit;

  const ClosingResult({
    required this.lines,
    required this.totalRevenue,
    required this.totalExpenses,
    required this.netProfit,
  });
}

/// Builds balanced year-end/period closing entry zeroing out R (4xxx) & X (5xxx)
/// into Retained Earnings ([retainedEarningsCode], default '3100').
ClosingResult buildClosingEntryLines(
  AccountingBooks books, {
  required String fromDate,
  required String toDate,
  String retainedEarningsCode = '3100',
}) {
  final balances = <String, Decimal>{};
  for (final a in books.accounts) {
    if (a.type == 'R' || a.type == 'X') balances[a.code] = Decimal.zero;
  }
  for (final e in books.entries) {
    if (e.date.compareTo(fromDate) < 0 || e.date.compareTo(toDate) > 0)
      continue;
    for (final l in e.lines) {
      final acct = books.accountByCode(l.code);
      if (acct == null || (acct.type != 'R' && acct.type != 'X')) continue;
      if (acct.type == 'R') {
        balances[l.code] =
            (balances[l.code] ?? Decimal.zero) + (l.credit - l.debit);
      } else {
        balances[l.code] =
            (balances[l.code] ?? Decimal.zero) + (l.debit - l.credit);
      }
    }
  }

  final lines = <JournalLine>[];
  var revSum = Decimal.zero;
  var expSum = Decimal.zero;

  for (final a in books.sortedAccounts()) {
    final bal = balances[a.code] ?? Decimal.zero;
    if (bal == Decimal.zero) continue;
    if (a.type == 'R') {
      revSum += bal;
      if (bal > Decimal.zero) {
        lines.add(JournalLine(code: a.code, debit: bal, credit: Decimal.zero));
      } else {
        lines.add(JournalLine(code: a.code, debit: Decimal.zero, credit: -bal));
      }
    } else if (a.type == 'X') {
      expSum += bal;
      if (bal > Decimal.zero) {
        lines.add(JournalLine(code: a.code, debit: Decimal.zero, credit: bal));
      } else {
        lines.add(JournalLine(code: a.code, debit: -bal, credit: Decimal.zero));
      }
    }
  }

  final net = revSum - expSum;
  if (net > Decimal.zero) {
    lines.add(JournalLine(
        code: retainedEarningsCode, debit: Decimal.zero, credit: net));
  } else if (net < Decimal.zero) {
    lines.add(JournalLine(
        code: retainedEarningsCode, debit: -net, credit: Decimal.zero));
  }

  return ClosingResult(
    lines: lines,
    totalRevenue: revSum,
    totalExpenses: expSum,
    netProfit: net,
  );
}

/// Builds opening balance rollover lines for Balance Sheet accounts (A, L, E)
/// as of [asOfDate] for starting a fresh fiscal year.
List<JournalLine> buildOpeningRolloverLines(
  AccountingBooks books, {
  required String asOfDate,
}) {
  final bal = <String, Decimal>{};
  for (final e in books.entries) {
    if (e.date.compareTo(asOfDate) > 0) continue;
    for (final l in e.lines) {
      final acct = books.accountByCode(l.code);
      if (acct == null ||
          (acct.type != 'A' && acct.type != 'L' && acct.type != 'E')) {
        continue;
      }
      bal[l.code] = (bal[l.code] ?? Decimal.zero) + (l.debit - l.credit);
    }
  }
  final lines = <JournalLine>[];
  for (final a in books.sortedAccounts()) {
    final net = bal[a.code] ?? Decimal.zero;
    if (net == Decimal.zero) continue;
    if (net > Decimal.zero) {
      lines.add(JournalLine(code: a.code, debit: net, credit: Decimal.zero));
    } else {
      lines.add(JournalLine(code: a.code, debit: Decimal.zero, credit: -net));
    }
  }
  return lines;
}

// ============================================================================
// #5 Roles, Permissions, Audit Trail & Journal Reversal
// ============================================================================

const List<String> userRoles = ['owner', 'accountant', 'auditor'];

class AppUser {
  final int id;
  final String name;
  final String role; // 'owner' | 'accountant' | 'auditor'
  final bool isActive;
  final String createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    this.isActive = true,
    this.createdAt = '',
  });

  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
        id: (m['id'] as num?)?.toInt() ?? 0,
        name: (m['name'] ?? '').toString(),
        role: (m['role'] ?? 'owner').toString(),
        isActive: ((m['is_active'] as num?) ?? 1) != 0,
        createdAt: (m['created_at'] ?? '').toString(),
      );
}

class RolePermissions {
  static bool canPost(String role) => role == 'owner' || role == 'accountant';
  static bool canReverse(String role) =>
      role == 'owner' || role == 'accountant';
  static bool canClosePeriod(String role) => role == 'owner';
  static bool canManageUsers(String role) => role == 'owner';
  static bool isReadOnly(String role) => role == 'auditor';
}

/// Builds equal-and-opposite reversal lines for an existing [JournalEntry].
List<JournalLine> buildReversalLines(JournalEntry entry) {
  return entry.lines
      .map(
        (l) => JournalLine(
          code: l.code,
          debit: l.credit,
          credit: l.debit,
          costCenter: l.costCenter,
          currency: l.currency,
          fxRate: l.fxRate,
          foreignAmount: l.foreignAmount,
        ),
      )
      .toList();
}

// ============================================================================
// #6 Extended Financial Reports (Cash Flow, Equity, Comparative, Cost Center)
// ============================================================================

class CashFlowStatement {
  final Decimal netProfit;
  final Decimal workingCapitalChange;
  final Decimal operatingCashFlow;
  final Decimal investingCashFlow;
  final Decimal financingCashFlow;
  final Decimal netCashChange;
  final Decimal openingCash;
  final Decimal closingCash;

  const CashFlowStatement({
    required this.netProfit,
    required this.workingCapitalChange,
    required this.operatingCashFlow,
    required this.investingCashFlow,
    required this.financingCashFlow,
    required this.netCashChange,
    required this.openingCash,
    required this.closingCash,
  });
}

Decimal _netMovement(
  AccountingBooks books,
  bool Function(String code, String type) match, {
  String? fromDate,
  String? toDate,
}) {
  var sum = Decimal.zero;
  for (final e in books.entries) {
    if (fromDate != null && e.date.compareTo(fromDate) < 0) continue;
    if (toDate != null && e.date.compareTo(toDate) > 0) continue;
    for (final l in e.lines) {
      final acct = books.accountByCode(l.code);
      if (acct == null || !match(l.code, acct.type)) continue;
      sum += (l.debit - l.credit);
    }
  }
  return sum;
}

/// Indirect Cash Flow Statement for [fromDate]..[toDate].
CashFlowStatement buildCashFlowStatement(
  AccountingBooks books, {
  required String fromDate,
  required String toDate,
}) {
  bool isCash(String code, String _) => code == '1010' || code == '1020';

  // Opening cash strictly before fromDate
  var openingCash = Decimal.zero;
  for (final e in books.entries) {
    if (e.date.compareTo(fromDate) >= 0) continue;
    for (final l in e.lines) {
      if (isCash(l.code, '')) openingCash += (l.debit - l.credit);
    }
  }

  // Net profit in period
  final revCredit = -_netMovement(
    books,
    (_, t) => t == 'R',
    fromDate: fromDate,
    toDate: toDate,
  );
  final expDebit = _netMovement(
    books,
    (_, t) => t == 'X',
    fromDate: fromDate,
    toDate: toDate,
  );
  final netProfit = revCredit - expDebit;

  // Working capital (non-cash current assets 1100,1200,1300 & current liabilities 2010..2300)
  final nonCashCurrentAssetsDelta = _netMovement(
    books,
    (c, t) => t == 'A' && !isCash(c, t) && c.compareTo('1500') < 0,
    fromDate: fromDate,
    toDate: toDate,
  );
  final currentLiabDelta = -_netMovement(
    books,
    (c, t) => t == 'L' && c.compareTo('2500') < 0,
    fromDate: fromDate,
    toDate: toDate,
  );
  final workingCapitalChange = currentLiabDelta - nonCashCurrentAssetsDelta;
  final operating = netProfit + workingCapitalChange;

  // Investing: fixed assets (1500..1999)
  final investing = -_netMovement(
    books,
    (c, t) => t == 'A' && c.compareTo('1500') >= 0,
    fromDate: fromDate,
    toDate: toDate,
  );

  // Financing: Equity (excluding retained earnings/closing) & long-term liabilities
  final financing = -_netMovement(
    books,
    (c, t) =>
        (t == 'E' && c != '3100') || (t == 'L' && c.compareTo('2500') >= 0),
    fromDate: fromDate,
    toDate: toDate,
  );

  final periodCashDelta = _netMovement(
    books,
    isCash,
    fromDate: fromDate,
    toDate: toDate,
  );

  return CashFlowStatement(
    netProfit: netProfit,
    workingCapitalChange: workingCapitalChange,
    operatingCashFlow: operating,
    investingCashFlow: investing,
    financingCashFlow: financing,
    netCashChange: periodCashDelta,
    openingCash: openingCash,
    closingCash: openingCash + periodCashDelta,
  );
}

class EquityStatement {
  final Decimal openingEquity;
  final Decimal capitalContributions;
  final Decimal netIncome;
  final Decimal drawings;
  final Decimal closingEquity;

  const EquityStatement({
    required this.openingEquity,
    required this.capitalContributions,
    required this.netIncome,
    required this.drawings,
    required this.closingEquity,
  });
}

EquityStatement buildEquityStatement(
  AccountingBooks books, {
  required String fromDate,
  required String toDate,
}) {
  var openingEquity = Decimal.zero;
  for (final e in books.entries) {
    if (e.date.compareTo(fromDate) >= 0) continue;
    for (final l in e.lines) {
      final acct = books.accountByCode(l.code);
      if (acct == null) continue;
      if (acct.type == 'E' || acct.type == 'R' || acct.type == 'X') {
        openingEquity += (l.credit - l.debit);
      }
    }
  }

  final contrib = -_netMovement(
    books,
    (c, t) => t == 'E' && c == '3010',
    fromDate: fromDate,
    toDate: toDate,
  );
  final drawings = _netMovement(
    books,
    (c, t) => t == 'E' && c == '3020',
    fromDate: fromDate,
    toDate: toDate,
  );
  final rev = -_netMovement(books, (_, t) => t == 'R',
      fromDate: fromDate, toDate: toDate);
  final exp = _netMovement(books, (_, t) => t == 'X',
      fromDate: fromDate, toDate: toDate);
  final netIncome = rev - exp;
  final closing = openingEquity + contrib + netIncome - drawings;

  return EquityStatement(
    openingEquity: openingEquity,
    capitalContributions: contrib,
    netIncome: netIncome,
    drawings: drawings,
    closingEquity: closing,
  );
}

class ComparativeRow {
  final String label;
  final Decimal period1;
  final Decimal period2;
  final Decimal variance;
  final double variancePct;

  const ComparativeRow({
    required this.label,
    required this.period1,
    required this.period2,
    required this.variance,
    required this.variancePct,
  });
}

List<ComparativeRow> buildComparativeIncomeStatement(
  AccountingBooks books, {
  required String p1From,
  required String p1To,
  required String p2From,
  required String p2To,
}) {
  Decimal rev(String f, String t) =>
      -_netMovement(books, (_, tp) => tp == 'R', fromDate: f, toDate: t);
  Decimal exp(String f, String t) =>
      _netMovement(books, (_, tp) => tp == 'X', fromDate: f, toDate: t);

  final r1 = rev(p1From, p1To);
  final r2 = rev(p2From, p2To);
  final e1 = exp(p1From, p1To);
  final e2 = exp(p2From, p2To);
  final n1 = r1 - e1;
  final n2 = r2 - e2;

  ComparativeRow mk(String label, Decimal a, Decimal b) {
    final diff = b - a;
    final pct = a == Decimal.zero
        ? 0.0
        : (diff.toDouble() / a.toDouble().abs()) * 100.0;
    return ComparativeRow(
        label: label, period1: a, period2: b, variance: diff, variancePct: pct);
  }

  return [
    mk('Revenue', r1, r2),
    mk('Expenses', e1, e2),
    mk('Net Profit', n1, n2),
  ];
}

class CostCenterSummary {
  final String costCenter;
  final Decimal revenue;
  final Decimal expenses;
  final Decimal netProfit;

  const CostCenterSummary({
    required this.costCenter,
    required this.revenue,
    required this.expenses,
    required this.netProfit,
  });
}

List<CostCenterSummary> buildCostCenterReport(
  AccountingBooks books, {
  String? fromDate,
  String? toDate,
}) {
  final revMap = <String, Decimal>{};
  final expMap = <String, Decimal>{};

  for (final e in books.entries) {
    if (fromDate != null && e.date.compareTo(fromDate) < 0) continue;
    if (toDate != null && e.date.compareTo(toDate) > 0) continue;
    for (final l in e.lines) {
      final acct = books.accountByCode(l.code);
      if (acct == null || (acct.type != 'R' && acct.type != 'X')) continue;
      final cc = l.costCenter.trim().isEmpty ? 'General' : l.costCenter.trim();
      if (acct.type == 'R') {
        revMap[cc] = (revMap[cc] ?? Decimal.zero) + (l.credit - l.debit);
      } else {
        expMap[cc] = (expMap[cc] ?? Decimal.zero) + (l.debit - l.credit);
      }
    }
  }

  final keys = {...revMap.keys, ...expMap.keys}.toList()..sort();
  return keys.map((cc) {
    final r = revMap[cc] ?? Decimal.zero;
    final x = expMap[cc] ?? Decimal.zero;
    return CostCenterSummary(
        costCenter: cc, revenue: r, expenses: x, netProfit: r - x);
  }).toList();
}

// ============================================================================
// #7 Bank Reconciliation
// ============================================================================

class BankStatementLine {
  final int id;
  final String stmtDate;
  final String description;
  final String reference;
  final double amount;
  final String direction; // 'in' | 'out'
  final int? matchedEntryId;
  final String status; // 'unmatched' | 'matched' | 'ignored'

  const BankStatementLine({
    required this.id,
    required this.stmtDate,
    required this.description,
    this.reference = '',
    required this.amount,
    required this.direction,
    this.matchedEntryId,
    this.status = 'unmatched',
  });

  factory BankStatementLine.fromMap(Map<String, dynamic> m) =>
      BankStatementLine(
        id: (m['id'] as num?)?.toInt() ?? 0,
        stmtDate: (m['stmt_date'] ?? '').toString(),
        description: (m['description'] ?? '').toString(),
        reference: (m['reference'] ?? '').toString(),
        amount: ((m['amount'] as num?) ?? 0).toDouble(),
        direction: (m['direction'] ?? 'in').toString(),
        matchedEntryId: (m['matched_entry_id'] as num?)?.toInt(),
        status: (m['status'] ?? 'unmatched').toString(),
      );
}

class GlBankMovement {
  final int entryId;
  final String date;
  final String description;
  final double amount;
  final String direction; // 'in' (debit 1020) | 'out' (credit 1020)

  const GlBankMovement({
    required this.entryId,
    required this.date,
    required this.description,
    required this.amount,
    required this.direction,
  });
}

class BankReconResult {
  final List<({BankStatementLine bankLine, GlBankMovement glMove})> matched;
  final List<BankStatementLine> unmatchedBankLines;
  final List<GlBankMovement> unmatchedGlMovements;
  final double statementNet;
  final double glBalance;
  final double difference;

  const BankReconResult({
    required this.matched,
    required this.unmatchedBankLines,
    required this.unmatchedGlMovements,
    required this.statementNet,
    required this.glBalance,
    required this.difference,
  });
}

BankReconResult reconcileBankStatement({
  required List<BankStatementLine> statementLines,
  required AccountingBooks books,
  String bankCode = '1020',
}) {
  final glMoves = <GlBankMovement>[];
  var glBal = 0.0;
  for (final e in books.entries) {
    for (final l in e.lines) {
      if (l.code != bankCode) continue;
      final d = l.debit.toDouble();
      final c = l.credit.toDouble();
      glBal += (d - c);
      if (d > 0) {
        glMoves.add(GlBankMovement(
          entryId: e.id,
          date: e.date,
          description: e.desc,
          amount: d,
          direction: 'in',
        ));
      } else if (c > 0) {
        glMoves.add(GlBankMovement(
          entryId: e.id,
          date: e.date,
          description: e.desc,
          amount: c,
          direction: 'out',
        ));
      }
    }
  }

  final usedGl = <int>{};
  final matched = <({BankStatementLine bankLine, GlBankMovement glMove})>[];
  final unmatchedBank = <BankStatementLine>[];

  var stmtNet = 0.0;
  for (final s in statementLines) {
    if (s.status == 'ignored') continue;
    stmtNet += s.direction == 'in' ? s.amount : -s.amount;

    // 1. Explicit manual match
    if (s.matchedEntryId != null) {
      final hitIdx = glMoves.indexWhere(
        (g) =>
            g.entryId == s.matchedEntryId &&
            !usedGl.contains(glMoves.indexOf(g)),
      );
      if (hitIdx != -1) {
        usedGl.add(hitIdx);
        matched.add((bankLine: s, glMove: glMoves[hitIdx]));
        continue;
      }
    }

    // 2. Auto-match by direction + exact amount (within 0.01) + date <= 3 days
    final sDate = DateTime.tryParse(s.stmtDate);
    int? bestIdx;
    int bestDays = 999;
    for (var i = 0; i < glMoves.length; i++) {
      if (usedGl.contains(i)) continue;
      final g = glMoves[i];
      if (g.direction != s.direction) continue;
      if ((g.amount - s.amount).abs() > 0.01) continue;
      final gDate = DateTime.tryParse(g.date);
      final days = (sDate != null && gDate != null)
          ? sDate.difference(gDate).inDays.abs()
          : 0;
      if (days <= 3 && days < bestDays) {
        bestDays = days;
        bestIdx = i;
      }
    }

    if (bestIdx != null) {
      usedGl.add(bestIdx);
      matched.add((bankLine: s, glMove: glMoves[bestIdx]));
    } else {
      unmatchedBank.add(s);
    }
  }

  final unmatchedGl = <GlBankMovement>[];
  for (var i = 0; i < glMoves.length; i++) {
    if (!usedGl.contains(i)) unmatchedGl.add(glMoves[i]);
  }

  return BankReconResult(
    matched: matched,
    unmatchedBankLines: unmatchedBank,
    unmatchedGlMovements: unmatchedGl,
    statementNet: stmtNet,
    glBalance: glBal,
    difference: stmtNet - glBal,
  );
}

// ============================================================================
// #8 Multi-Currency & Realized FX Gain / Loss
// ============================================================================

/// Returns realized FX Gain (>0) or Loss (<0) in base currency when settling
/// [foreignAmount] booked at [bookingRate] and settled at [settlementRate].
double computeFxGainLoss({
  required double foreignAmount,
  required double bookingRate,
  required double settlementRate,
  required bool isReceivable,
}) {
  final bookedBase = foreignAmount * bookingRate;
  final settledBase = foreignAmount * settlementRate;
  return isReceivable ? (settledBase - bookedBase) : (bookedBase - settledBase);
}

/// Builds balanced GL settlement lines including realized FX Gain ('4150') or Loss ('5160').
List<JournalLine> buildFxSettlementLines({
  required double foreignAmount,
  required double bookingRate,
  required double settlementRate,
  required bool isReceivable,
  required String cashOrBankCode,
  required String partyGlCode,
  required String currency,
}) {
  if (foreignAmount <= 0 || bookingRate <= 0 || settlementRate <= 0)
    return const [];
  final dBooked = _d2(foreignAmount * bookingRate);
  final dSettled = _d2(foreignAmount * settlementRate);
  final fxDiff = dSettled - dBooked; // if receivable: >0 gain, <0 loss

  if (isReceivable) {
    final lines = <JournalLine>[
      JournalLine(
        code: cashOrBankCode,
        debit: dSettled,
        credit: Decimal.zero,
        currency: currency,
        fxRate: settlementRate,
        foreignAmount: foreignAmount,
      ),
      JournalLine(
        code: partyGlCode,
        debit: Decimal.zero,
        credit: dBooked,
        currency: currency,
        fxRate: bookingRate,
        foreignAmount: foreignAmount,
      ),
    ];
    if (fxDiff > Decimal.zero) {
      lines.add(JournalLine(code: '4150', debit: Decimal.zero, credit: fxDiff));
    } else if (fxDiff < Decimal.zero) {
      lines
          .add(JournalLine(code: '5160', debit: -fxDiff, credit: Decimal.zero));
    }
    return lines;
  } else {
    // Payable: Dr AP at bookedBase, Cr Cash at settledBase
    final lines = <JournalLine>[
      JournalLine(
        code: partyGlCode,
        debit: dBooked,
        credit: Decimal.zero,
        currency: currency,
        fxRate: bookingRate,
        foreignAmount: foreignAmount,
      ),
      JournalLine(
        code: cashOrBankCode,
        debit: Decimal.zero,
        credit: dSettled,
        currency: currency,
        fxRate: settlementRate,
        foreignAmount: foreignAmount,
      ),
    ];
    if (dBooked > dSettled) {
      // Paid less base currency -> FX Gain
      lines.add(JournalLine(
          code: '4150', debit: Decimal.zero, credit: dBooked - dSettled));
    } else if (dSettled > dBooked) {
      // Paid more base currency -> FX Loss
      lines.add(JournalLine(
          code: '5160', debit: dSettled - dBooked, credit: Decimal.zero));
    }
    return lines;
  }
}

// ============================================================================
// #9 Periodic VAT Return & Zakat Calculation
// ============================================================================

class TaxZakatReturn {
  final String fromDate;
  final String toDate;
  final double outputVat;
  final double inputVat;
  final double zeroRatedSales;
  final double exemptSales;
  final double netVatDue;
  final double zakatableAssets;
  final double deductibleLiabilities;
  final double zakatBase;
  final double zakatDue;

  const TaxZakatReturn({
    required this.fromDate,
    required this.toDate,
    required this.outputVat,
    required this.inputVat,
    required this.zeroRatedSales,
    required this.exemptSales,
    required this.netVatDue,
    required this.zakatableAssets,
    required this.deductibleLiabilities,
    required this.zakatBase,
    required this.zakatDue,
  });
}

TaxZakatReturn buildTaxAndZakatReturn({
  required List<Map<String, dynamic>> invoices,
  required AccountingBooks books,
  required String fromDate,
  required String toDate,
  double zakatRate = 0.025,
}) {
  var outputVat = 0.0;
  var inputVat = 0.0;
  var zeroRated = 0.0;
  var exempt = 0.0;

  for (final inv in invoices) {
    final dt = (inv['created_at'] ?? '').toString();
    if (dt.compareTo(fromDate) < 0 || dt.compareTo(toDate) > 0) continue;
    final docType = (inv['doc_type'] ?? 'sale').toString();
    final taxCat = (inv['tax_category'] ?? 'standard').toString();
    final total = ((inv['total'] as num?) ?? 0).toDouble();
    final rate = ((inv['tax_rate'] as num?) ?? 0).toDouble();
    final net = rate > 0 ? (total / (1 + rate / 100.0)) : total;
    final vat = total - net;

    if (docType == 'sale' || docType == 'debit_note') {
      if (taxCat == 'zero_rated') {
        zeroRated += net;
      } else if (taxCat == 'exempt') {
        exempt += net;
      } else {
        outputVat += vat;
      }
    } else if (docType == 'sale_return' || docType == 'credit_note') {
      if (taxCat == 'zero_rated') {
        zeroRated -= net;
      } else if (taxCat == 'exempt') {
        exempt -= net;
      } else {
        outputVat -= vat;
      }
    } else if (docType == 'purchase') {
      if (taxCat == 'standard') inputVat += vat;
    } else if (docType == 'purchase_return') {
      if (taxCat == 'standard') inputVat -= vat;
    }
  }

  // Zakat Base as of toDate: Cash (1010, 1020) + AR (1100) + Inventory (1200) - Current Liabilities (2010..2300)
  final zakatableAssets = _netMovement(
    books,
    (c, t) => t == 'A' && c.compareTo('1500') < 0,
    toDate: toDate,
  ).toDouble();
  final deductibleLiab = -_netMovement(
    books,
    (c, t) => t == 'L' && c.compareTo('2500') < 0,
    toDate: toDate,
  ).toDouble();
  final zakatBase =
      zakatableAssets - (deductibleLiab > 0 ? deductibleLiab : 0.0);
  final zakatDue = zakatBase > 0 ? zakatBase * zakatRate : 0.0;

  return TaxZakatReturn(
    fromDate: fromDate,
    toDate: toDate,
    outputVat: outputVat,
    inputVat: inputVat,
    zeroRatedSales: zeroRated,
    exemptSales: exempt,
    netVatDue: outputVat - inputVat,
    zakatableAssets: zakatableAssets,
    deductibleLiabilities: deductibleLiab,
    zakatBase: zakatBase,
    zakatDue: zakatDue,
  );
}
