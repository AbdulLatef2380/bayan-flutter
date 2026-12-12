import 'dart:convert';
import 'dart:typed_data';

import 'package:decimal/decimal.dart';

import 'accounting_books.dart';

Decimal _d2s(double v) => Decimal.parse(v.toStringAsFixed(2));

// ============================================================================
// #10 Fixed Assets & Monthly Depreciation
// ============================================================================

class FixedAsset {
  final int id;
  final String assetCode;
  final String name;
  final String purchaseDate;
  final double cost;
  final double salvageValue;
  final int usefulLifeMonths;
  final String method; // 'straight_line' | 'declining'
  final double accumulatedDep;
  final String lastDepDate;

  const FixedAsset({
    required this.id,
    this.assetCode = '',
    required this.name,
    required this.purchaseDate,
    required this.cost,
    this.salvageValue = 0,
    required this.usefulLifeMonths,
    this.method = 'straight_line',
    this.accumulatedDep = 0,
    this.lastDepDate = '',
  });

  double get netBookValue => (cost - accumulatedDep).clamp(0, cost);
  double get accumulatedDepreciation => accumulatedDep;
  String get code => assetCode;
  bool get isFullyDepreciated => netBookValue <= salvageValue + 0.01;

  factory FixedAsset.fromMap(Map<String, dynamic> m) => FixedAsset(
        id: (m['id'] as num?)?.toInt() ?? 0,
        assetCode: (m['asset_code'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        purchaseDate: (m['purchase_date'] ?? '').toString(),
        cost: ((m['cost'] as num?) ?? 0).toDouble(),
        salvageValue: ((m['salvage_value'] as num?) ?? 0).toDouble(),
        usefulLifeMonths: ((m['useful_life_months'] as num?) ?? 12).toInt(),
        method: (m['method'] ?? 'straight_line').toString(),
        accumulatedDep: ((m['accumulated_dep'] as num?) ?? 0).toDouble(),
        lastDepDate: (m['last_dep_date'] ?? '').toString(),
      );
}

double computeMonthlyDepreciation(FixedAsset asset) {
  if (asset.usefulLifeMonths <= 0 || asset.isFullyDepreciated) return 0.0;
  final remainingDepreciable = asset.netBookValue - asset.salvageValue;
  if (remainingDepreciable <= 0) return 0.0;

  double raw;
  if (asset.method == 'declining') {
    final rate = 2.0 / asset.usefulLifeMonths;
    raw = asset.netBookValue * rate;
  } else {
    raw = (asset.cost - asset.salvageValue) / asset.usefulLifeMonths;
  }
  final clamped = raw > remainingDepreciable ? remainingDepreciable : raw;
  return double.parse(clamped.toStringAsFixed(2));
}

List<JournalLine> buildDepreciationEntryLines(double totalDepreciation) {
  if (totalDepreciation <= 0) return const [];
  final d = _d2s(totalDepreciation);
  return [
    JournalLine(code: '5130', debit: d, credit: Decimal.zero),
    JournalLine(code: '1590', debit: Decimal.zero, credit: d),
  ];
}

// ============================================================================
// #11 Budgets vs Actuals & Overrun Alerts
// ============================================================================

class BudgetItem {
  final int id;
  final String accountCode;
  final String periodName;
  final String fromDate;
  final String toDate;
  final double plannedAmount;

  const BudgetItem({
    required this.id,
    required this.accountCode,
    required this.periodName,
    required this.fromDate,
    required this.toDate,
    required this.plannedAmount,
  });

  factory BudgetItem.fromMap(Map<String, dynamic> m) => BudgetItem(
        id: (m['id'] as num?)?.toInt() ?? 0,
        accountCode: (m['account_code'] ?? '').toString(),
        periodName: (m['period_name'] ?? '').toString(),
        fromDate: (m['from_date'] ?? '').toString(),
        toDate: (m['to_date'] ?? '').toString(),
        plannedAmount: ((m['planned_amount'] as num?) ?? 0).toDouble(),
      );

  dynamic operator [](String key) => <String, dynamic>{
        'id': id,
        'account_code': accountCode,
        'period_name': periodName,
        'from_date': fromDate,
        'to_date': toDate,
        'planned_amount': plannedAmount,
      }[key];
}

class BudgetVariance {
  final BudgetItem budget;
  final String accountName;
  final double actualAmount;
  final double remaining;
  final double utilizationPct;
  final bool isOverBudget;

  const BudgetVariance({
    required this.budget,
    required this.accountName,
    required this.actualAmount,
    required this.remaining,
    required this.utilizationPct,
    required this.isOverBudget,
  });
}

List<BudgetVariance> buildBudgetVsActual({
  required List<BudgetItem> budgets,
  required AccountingBooks books,
}) {
  return budgets.map((b) {
    final acc = books.accountByCode(b.accountCode);
    var actual = 0.0;
    for (final e in books.entries) {
      if (e.date.compareTo(b.fromDate) < 0 || e.date.compareTo(b.toDate) > 0)
        continue;
      for (final l in e.lines) {
        if (l.code != b.accountCode) continue;
        final net = (acc?.type == 'R' || acc?.type == 'L' || acc?.type == 'E')
            ? (l.credit - l.debit).toDouble()
            : (l.debit - l.credit).toDouble();
        actual += net;
      }
    }
    final rem = b.plannedAmount - actual;
    final pct = b.plannedAmount <= 0 ? 0.0 : (actual / b.plannedAmount) * 100.0;
    return BudgetVariance(
      budget: b,
      accountName: acc?.name ?? b.accountCode,
      actualAmount: actual,
      remaining: rem,
      utilizationPct: pct,
      isOverBudget: b.plannedAmount > 0 && actual > b.plannedAmount,
    );
  }).toList();
}

// ============================================================================
// #12 Recurring Entries, Accruals & Prepayments
// ============================================================================

class RecurringEntryTemplate {
  final int id;
  final String title;
  final String kind; // 'recurring' | 'accrual' | 'prepaid'
  final String frequency; // 'monthly' | 'quarterly' | 'yearly'
  final String nextRunDate;
  final List<List<dynamic>> lines;
  final bool isActive;
  final String lastRunDate;

  const RecurringEntryTemplate({
    required this.id,
    required this.title,
    this.kind = 'recurring',
    this.frequency = 'monthly',
    required this.nextRunDate,
    required this.lines,
    this.isActive = true,
    this.lastRunDate = '',
  });

  bool isDueOn(String isoDate) =>
      isActive && nextRunDate.compareTo(isoDate) <= 0;

  dynamic operator [](String key) => <String, dynamic>{
        'id': id,
        'title': title,
        'kind': kind,
        'frequency': frequency,
        'next_run': nextRunDate,
        'next_run_date': nextRunDate,
        'lines': lines,
        'is_active': isActive ? 1 : 0,
      }[key];

  factory RecurringEntryTemplate.fromMap(Map<String, dynamic> m) {
    final raw = m['lines_json'];
    final decoded = raw is String && raw.isNotEmpty
        ? jsonDecode(raw)
        : (m['lines'] ?? const []);
    final linesList =
        (decoded as List).map((e) => (e as List).toList()).toList();
    return RecurringEntryTemplate(
      id: (m['id'] as num?)?.toInt() ?? 0,
      title: (m['title'] ?? '').toString(),
      kind: (m['kind'] ?? 'recurring').toString(),
      frequency: (m['frequency'] ?? 'monthly').toString(),
      nextRunDate: (m['next_run_date'] ?? '').toString(),
      lines: linesList,
      isActive: ((m['is_active'] as num?) ?? 1) != 0,
      lastRunDate: (m['last_run_date'] ?? '').toString(),
    );
  }
}

String computeNextRunDate(String currentIso, String frequency) {
  final dt = DateTime.tryParse(currentIso) ?? DateTime.now();
  final addMonths = switch (frequency) {
    'quarterly' => 3,
    'yearly' => 12,
    _ => 1,
  };
  final totalMonths = dt.year * 12 + (dt.month - 1) + addMonths;
  final nextYear = totalMonths ~/ 12;
  final nextMonth = (totalMonths % 12) + 1;
  final daysInMonth = DateTime(nextYear, nextMonth + 1, 0).day;
  final nextDay = dt.day > daysInMonth ? daysInMonth : dt.day;
  return '${nextYear.toString().padLeft(4, '0')}-${nextMonth.toString().padLeft(2, '0')}-${nextDay.toString().padLeft(2, '0')}';
}

// ============================================================================
// #13 Payroll, Advances & Deductions
// ============================================================================

class Employee {
  final int id;
  final String name;
  final String role;
  final double baseSalary;
  final double allowances;
  final double advanceBalance;
  final double defaultDeduction;
  final bool isActive;

  const Employee({
    required this.id,
    required this.name,
    this.role = '',
    required this.baseSalary,
    this.allowances = 0,
    this.advanceBalance = 0,
    this.defaultDeduction = 0,
    this.isActive = true,
  });

  factory Employee.fromMap(Map<String, dynamic> m) => Employee(
        id: (m['id'] as num?)?.toInt() ?? 0,
        name: (m['name'] ?? '').toString(),
        role: (m['role'] ?? '').toString(),
        baseSalary: ((m['base_salary'] as num?) ?? 0).toDouble(),
        allowances: ((m['allowances'] as num?) ?? 0).toDouble(),
        advanceBalance: ((m['advance_balance'] as num?) ?? 0).toDouble(),
        defaultDeduction: ((m['default_deduction'] as num?) ?? 0).toDouble(),
        isActive: ((m['is_active'] as num?) ?? 1) != 0,
      );
}

class PayrollSummary {
  final double grossPay;
  final double advancesDeducted;
  final double otherDeductions;
  final double netPay;
  final Map<int, double> advanceDeductedByEmp;

  const PayrollSummary({
    required this.grossPay,
    required this.advancesDeducted,
    required this.otherDeductions,
    required this.netPay,
    required this.advanceDeductedByEmp,
  });
}

PayrollSummary computePayrollRun(List<Employee> employees) {
  var gross = 0.0;
  var advDed = 0.0;
  var otherDed = 0.0;
  final byEmp = <int, double>{};

  for (final e in employees) {
    if (!e.isActive) continue;
    final empGross = e.baseSalary + e.allowances;
    final empOther = e.defaultDeduction.clamp(0.0, empGross);
    final availableForAdv = empGross - empOther;
    final empAdv = e.advanceBalance > 0
        ? (e.advanceBalance > availableForAdv
            ? availableForAdv
            : e.advanceBalance)
        : 0.0;
    gross += empGross;
    advDed += empAdv;
    otherDed += empOther;
    if (empAdv > 0) byEmp[e.id] = empAdv;
  }
  return PayrollSummary(
    grossPay: gross,
    advancesDeducted: advDed,
    otherDeductions: otherDed,
    netPay: gross - advDed - otherDed,
    advanceDeductedByEmp: byEmp,
  );
}

List<JournalLine> buildPayrollJournalLines({
  required PayrollSummary summary,
  String cashOrBankCode = '1020',
}) {
  if (summary.grossPay <= 0) return const [];
  final dGross = _d2s(summary.grossPay);
  final dAdv = _d2s(summary.advancesDeducted);
  final dOther = _d2s(summary.otherDeductions);
  final dNet = dGross - dAdv - dOther;

  final lines = <JournalLine>[
    JournalLine(code: '5110', debit: dGross, credit: Decimal.zero),
  ];
  if (dAdv > Decimal.zero) {
    lines.add(JournalLine(code: '1300', debit: Decimal.zero, credit: dAdv));
  }
  if (dOther > Decimal.zero) {
    lines.add(JournalLine(code: '2200', debit: Decimal.zero, credit: dOther));
  }
  if (dNet > Decimal.zero) {
    lines.add(
        JournalLine(code: cashOrBankCode, debit: Decimal.zero, credit: dNet));
  }
  return lines;
}

// ============================================================================
// #14 Dashboard KPIs & Charts
// ============================================================================

class MonthlyRevExp {
  final String month; // YYYY-MM
  final double revenue;
  final double expenses;

  const MonthlyRevExp({
    required this.month,
    required this.revenue,
    required this.expenses,
  });
}

class DashboardMetrics {
  final double cashBalance;
  final double receivables;
  final double payables;
  final double totalRevenue;
  final double totalExpenses;
  final double netProfit;
  final List<MonthlyRevExp> monthlySeries;
  final List<({String name, double total})> topCustomers;

  const DashboardMetrics({
    required this.cashBalance,
    required this.receivables,
    required this.payables,
    required this.totalRevenue,
    required this.totalExpenses,
    required this.netProfit,
    required this.monthlySeries,
    required this.topCustomers,
  });
}

DashboardMetrics buildDashboardMetrics({
  required AccountingBooks books,
  required List<Map<String, dynamic>> invoices,
}) {
  var cash = 0.0;
  var ar = 0.0;
  var ap = 0.0;
  var rev = 0.0;
  var exp = 0.0;
  final monthRev = <String, double>{};
  final monthExp = <String, double>{};

  for (final e in books.entries) {
    final ym = e.date.length >= 7 ? e.date.substring(0, 7) : e.date;
    for (final l in e.lines) {
      final d = l.debit.toDouble();
      final c = l.credit.toDouble();
      if (l.code == '1010' || l.code == '1020') cash += (d - c);
      if (l.code == '1100') ar += (d - c);
      if (l.code == '2010') ap += (c - d);
      final acc = books.accountByCode(l.code);
      if (acc?.type == 'R') {
        final v = c - d;
        rev += v;
        monthRev[ym] = (monthRev[ym] ?? 0.0) + v;
      } else if (acc?.type == 'X') {
        final v = d - c;
        exp += v;
        monthExp[ym] = (monthExp[ym] ?? 0.0) + v;
      }
    }
  }

  final months = {...monthRev.keys, ...monthExp.keys}.toList()..sort();
  final last6 = months.length > 6 ? months.sublist(months.length - 6) : months;
  final series = last6
      .map((m) => MonthlyRevExp(
            month: m,
            revenue: monthRev[m] ?? 0.0,
            expenses: monthExp[m] ?? 0.0,
          ))
      .toList();

  final custTotals = <String, double>{};
  for (final inv in invoices) {
    final dt = (inv['doc_type'] ?? 'sale').toString();
    if (dt != 'sale') continue;
    final name = (inv['customer'] ?? 'Cash').toString();
    final tot = ((inv['total'] as num?) ?? 0).toDouble();
    custTotals[name] = (custTotals[name] ?? 0.0) + tot;
  }
  final top = custTotals.entries
      .map((e) => (name: e.key, total: e.value))
      .toList()
    ..sort((a, b) => b.total.compareTo(a.total));

  return DashboardMetrics(
    cashBalance: cash,
    receivables: ar,
    payables: ap,
    totalRevenue: rev,
    totalExpenses: exp,
    netProfit: rev - exp,
    monthlySeries: series,
    topCustomers: top.take(5).toList(),
  );
}

// ============================================================================
// #15 ZATCA-style Base64 TLV QR Code Payload for Branded Invoices
// ============================================================================

String buildInvoiceQrPayload({
  required String sellerName,
  required String taxId,
  required String timestampIso,
  required double total,
  required double vatTotal,
}) {
  final builder = BytesBuilder();
  void addTlv(int tag, String val) {
    final bytes = utf8.encode(val);
    builder.addByte(tag);
    builder.addByte(bytes.length & 0xFF);
    builder.add(bytes);
  }

  addTlv(1, sellerName.isEmpty ? 'Bayan Pro' : sellerName);
  addTlv(2, taxId.isEmpty ? '0000000000' : taxId);
  addTlv(3, timestampIso);
  addTlv(4, total.toStringAsFixed(2));
  addTlv(5, vatTotal.toStringAsFixed(2));
  return base64Encode(builder.toBytes());
}
