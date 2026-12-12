import 'package:decimal/decimal.dart';
import 'errors.dart';
import 'formatting.dart';

const Map<String, String> accountTypes = {
  'A': 'Asset',
  'L': 'Liability',
  'E': 'Equity',
  'R': 'Revenue',
  'X': 'Expense',
};

const List<List<String>> defaultChart = [
  ['1010', 'Cash', 'A'],
  ['1020', 'Bank', 'A'],
  ['1100', 'Accounts receivable', 'A'],
  ['1200', 'Inventory', 'A'],
  ['1300', 'Prepaid expenses', 'A'],
  ['1500', 'Equipment', 'A'],
  ['1590', 'Accumulated depreciation', 'A'],
  ['2010', 'Accounts payable', 'L'],
  ['2100', 'Notes payable', 'L'],
  ['2200', 'Accrued expenses', 'L'],
  ['2300', 'VAT payable', 'L'],
  ['3010', "Owner's capital", 'E'],
  ['3020', "Owner's drawings", 'E'],
  ['3100', 'Retained earnings', 'E'],
  ['4010', 'Sales revenue', 'R'],
  ['4020', 'Sales returns', 'R'],
  ['4100', 'Other revenue', 'R'],
  ['4150', 'FX gain', 'R'],
  ['5010', 'Cost of goods sold', 'X'],
  ['5100', 'Rent expense', 'X'],
  ['5110', 'Salaries expense', 'X'],
  ['5120', 'Utilities expense', 'X'],
  ['5130', 'Depreciation expense', 'X'],
  ['5140', 'Advertising expense', 'X'],
  ['5150', 'Other expenses', 'X'],
  ['5160', 'FX loss', 'X'],
];

const List<List<String>> journalTemplates = [
  ['Owner investment', '1010', '3010'],
  ['Cash sale', '1010', '4010'],
  ['Credit sale', '1100', '4010'],
  ['Collect from customer', '1010', '1100'],
  ['Buy inventory (cash)', '1200', '1010'],
  ['Buy inventory (credit)', '1200', '2010'],
  ['Pay supplier', '2010', '1010'],
  ['Pay rent', '5100', '1010'],
  ['Pay salaries', '5110', '1010'],
  ['Buy equipment (cash)', '1500', '1010'],
  ['Record depreciation', '5130', '1590'],
  ['Owner drawings', '3020', '1010'],
  ['Record cost of goods sold', '5010', '1200'],
];

class Account {
  final String code;
  final String name;
  final String type; // A, L, E, R, X

  const Account({required this.code, required this.name, required this.type});

  Map<String, dynamic> toJson() => {'code': code, 'name': name, 'type': type};
}

class JournalLine {
  final String code;
  final Decimal debit;
  final Decimal credit;
  final String costCenter;
  final String currency;
  final double fxRate;
  final double foreignAmount;

  const JournalLine({
    required this.code,
    required this.debit,
    required this.credit,
    this.costCenter = '',
    this.currency = '',
    this.fxRate = 1.0,
    this.foreignAmount = 0.0,
  });

  List<dynamic> toJson() => [
        code,
        debit.toDouble(),
        credit.toDouble(),
        if (costCenter.isNotEmpty || currency.isNotEmpty) ...[
          costCenter,
          currency,
          fxRate,
          foreignAmount,
        ],
      ];
}

class JournalEntry {
  final int id;
  final String date;
  final String desc;
  final List<JournalLine> lines;
  final String currency;
  final double fxRate;
  final bool isReversal;

  const JournalEntry({
    required this.id,
    required this.date,
    required this.desc,
    required this.lines,
    this.currency = '',
    this.fxRate = 1.0,
    this.isReversal = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'desc': desc,
        'lines': lines.map((l) => l.toJson()).toList(),
        if (currency.isNotEmpty) 'currency': currency,
        if (fxRate != 1.0) 'fx_rate': fxRate,
        if (isReversal) 'is_reversal': true,
      };
}

String fiscalStartIso({DateTime? today, int fiscalMonth = 1}) {
  final now = today ?? DateTime.now();
  final y = now.month >= fiscalMonth ? now.year : now.year - 1;
  final mStr = fiscalMonth.toString().padLeft(2, '0');
  return '$y-$mStr-01';
}

class AccountingBooks {
  final List<Account> accounts;
  final List<JournalEntry> entries;
  int seq;
  final int fiscalMonth;
  final DateTime Function() clock;

  AccountingBooks({
    List<Account>? accounts,
    List<JournalEntry>? entries,
    this.seq = 1,
    this.fiscalMonth = 1,
    DateTime Function()? clock,
  })  : accounts = accounts ??
            defaultChart
                .map((r) => Account(code: r[0], name: r[1], type: r[2]))
                .toList(),
        entries = entries ?? [],
        clock = clock ?? DateTime.now;

  /// Convenience constructor retained for callers that want the standard chart.
  factory AccountingBooks.withDefaults() => AccountingBooks();

  Account? accountByCode(String code) {
    for (final a in accounts) {
      if (a.code == code) return a;
    }
    return null;
  }

  List<Account> sortedAccounts() {
    final copy = List<Account>.from(accounts);
    copy.sort((a, b) => a.code.compareTo(b.code));
    return copy;
  }

  String nextCode(String typ) {
    const bases = {'A': 1000, 'L': 2000, 'E': 3000, 'R': 4000, 'X': 5000};
    final base = bases[typ];
    if (base == null) {
      throw const CalcException(CalcError.invalid, 'Invalid account type');
    }
    var maxUsed = base;
    for (final a in accounts) {
      final parsed = int.tryParse(a.code);
      if (parsed != null && parsed >= base && parsed < base + 1000) {
        if (parsed > maxUsed) maxUsed = parsed;
      }
    }
    return (maxUsed + 10).toString();
  }

  String addAccount(String name, String typ, {String code = ''}) {
    final n = name.trim();
    var c = code.trim();
    if (n.isEmpty) {
      throw const CalcException(CalcError.invalid, 'Enter account name');
    }
    if (c.isNotEmpty) {
      if (!RegExp(r'^\d+$').hasMatch(c)) {
        throw const CalcException(CalcError.invalid, 'Invalid number');
      }
      if (accountByCode(c) != null) {
        throw const CalcException(CalcError.invalid, 'Code already exists');
      }
    } else {
      c = nextCode(typ);
    }
    accounts.add(Account(code: c, name: n, type: typ));
    return c;
  }

  bool accountUsed(String code) {
    for (final e in entries) {
      for (final l in e.lines) {
        if (l.code == code) return true;
      }
    }
    return false;
  }

  JournalEntry validateEntry(
    String date,
    String desc,
    List<List<dynamic>> rawLines,
  ) {
    final isoDate = parseDate(date);
    final out = <JournalLine>[];
    final tol = Decimal.parse('0.005');

    for (var i = 0; i < rawLines.length; i++) {
      final row = rawLines[i];
      final code = row[0] as String?;
      final d = Decimal.parse((row[1] as num).toString());
      final c = Decimal.parse((row[2] as num).toString());
      final idx = i + 1;

      if (code == null && d == Decimal.zero && c == Decimal.zero) {
        continue;
      }
      if (code == null) {
        throw CalcException(CalcError.invalid, 'Line $idx: choose an account');
      }
      if (d < Decimal.zero || c < Decimal.zero) {
        throw const CalcException(CalcError.invalid, 'Invalid number');
      }
      if (d > Decimal.zero && c > Decimal.zero) {
        throw CalcException(
          CalcError.invalid,
          'Line $idx: use debit or credit only',
        );
      }
      if (d == Decimal.zero && c == Decimal.zero) {
        throw CalcException(CalcError.invalid, 'Line $idx: enter an amount');
      }
      out.add(JournalLine(code: code, debit: d, credit: c));
    }

    if (out.length < 2) {
      throw const CalcException(CalcError.invalid, 'Add at least two lines');
    }

    var sumDr = Decimal.zero;
    var sumCr = Decimal.zero;
    for (final l in out) {
      sumDr += l.debit;
      sumCr += l.credit;
    }
    if ((sumDr - sumCr).abs() >= tol) {
      throw const CalcException(CalcError.invalid, 'Entry is not balanced');
    }

    return JournalEntry(
      id: seq,
      date: isoDate,
      desc: desc.trim(),
      lines: out,
    );
  }

  void postEntry({
    JournalEntry? entry,
    String? date,
    String? desc,
    List<JournalLine>? lines,
  }) {
    final e = entry ??
        JournalEntry(
          id: seq,
          date: parseDate(date ?? clock().toIso8601String()),
          desc: desc ?? '',
          lines: lines ?? const [],
        );
    if (e.lines.isEmpty) {
      throw const CalcException(
          CalcError.invalid, 'Journal entry must have at least one line');
    }
    var dr = Decimal.zero;
    var cr = Decimal.zero;
    for (final l in e.lines) {
      if (l.debit < Decimal.zero || l.credit < Decimal.zero) {
        throw const CalcException(
            CalcError.invalid, 'Debit/credit amounts cannot be negative');
      }
      dr += l.debit;
      cr += l.credit;
    }
    if ((dr - cr).abs() >= Decimal.parse('0.005') || dr <= Decimal.zero) {
      throw const CalcException(
          CalcError.invalid, 'Journal entry is unbalanced or zero');
    }
    entries.add(e);
    if (e.id >= seq) {
      seq = e.id + 1;
    }
  }

  Map<String, List<Decimal>> tally({String? since}) {
    final t = <String, List<Decimal>>{};
    for (final e in entries) {
      if (since != null && e.date.compareTo(since) < 0) {
        continue;
      }
      for (final l in e.lines) {
        final pair = t.putIfAbsent(l.code, () => [Decimal.zero, Decimal.zero]);
        pair[0] += l.debit;
        pair[1] += l.credit;
      }
    }
    return t;
  }

  String journalText() {
    final out = <String>[];
    for (final e in entries) {
      final header = '#${e.id}  ${fdate(e.date)}  ${e.desc}'.trimRight();
      out.add(header);
      for (final l in e.lines) {
        final a = accountByCode(l.code);
        final name = '${l.code}  ${a?.name ?? '?'}';
        final amt = l.debit > Decimal.zero
            ? 'Dr ${numfDecimal(l.debit, 2)}'
            : '      Cr ${numfDecimal(l.credit, 2)}';
        out.add('  $name    $amt');
      }
    }
    return out.join('\n');
  }

  List<List<dynamic>> ledger(String code, {String cur = 'SAR'}) {
    final t = tally();
    if (t.isEmpty) {
      throw const CalcException(CalcError.invalid, 'No journal entries yet');
    }
    final tol = Decimal.parse('0.005');

    if (code == '*') {
      final rows = <List<dynamic>>[
        ['Trial balance', ''],
      ];
      var dr = Decimal.zero;
      var cr = Decimal.zero;
      for (final a in sortedAccounts()) {
        final pair = t[a.code];
        if (pair != null) {
          final net = pair[0] - pair[1];
          final s = net >= Decimal.zero ? 'Dr' : 'Cr';
          final amt = net >= Decimal.zero ? net : -net;
          if (s == 'Dr') {
            dr += amt;
          } else {
            cr += amt;
          }
          rows.add([
            ['{}  {}', a.code, a.name],
            ['{} {}', s, numfDecimal(amt, 2)],
          ]);
        }
      }
      final diff = dr - cr;
      rows.addAll([
        ['Total debits', moneyDecimal(dr, cur: cur)],
        ['Total credits', moneyDecimal(cr, cur: cur)],
        ['Difference', moneyDecimal(diff, cur: cur), true],
        [
          'Status',
          diff.abs() < tol ? ['Balanced'] : ['Not balanced'],
        ],
      ]);
      return rows;
    }

    final a = accountByCode(code);
    if (a == null) {
      throw const CalcException(CalcError.invalid, 'Account not found');
    }
    final rows = <List<dynamic>>[
      [
        ['{}  {}', code, a.name],
        '',
      ],
    ];
    var run = Decimal.zero;
    var td = Decimal.zero;
    var tc = Decimal.zero;
    for (final e in entries) {
      for (final l in e.lines) {
        if (l.code != code) continue;
        run = run + l.debit - l.credit;
        td += l.debit;
        tc += l.credit;
        final s = l.debit > Decimal.zero ? 'Dr' : 'Cr';
        final amt = l.debit > Decimal.zero ? l.debit : l.credit;
        final rs = run >= Decimal.zero ? 'Dr' : 'Cr';
        final ra = run >= Decimal.zero ? run : -run;
        rows.add([
          ['{} · {}', fdate(e.date), e.desc.isNotEmpty ? e.desc : '#${e.id}'],
          [
            '{} {} | {} {}',
            s,
            numfDecimal(amt, 2),
            numfDecimal(ra, 2),
            rs,
          ],
        ]);
      }
    }
    if (rows.length == 1) {
      throw const CalcException(
          CalcError.invalid, 'No entries for this account');
    }
    final rs = run >= Decimal.zero ? 'Dr' : 'Cr';
    final ra = run >= Decimal.zero ? run : -run;
    rows.addAll([
      ['Total debits', moneyDecimal(td, cur: cur)],
      ['Total credits', moneyDecimal(tc, cur: cur)],
      [
        'Balance',
        ['{} {}', rs, moneyDecimal(ra, cur: cur)],
        true,
      ],
    ]);
    return rows;
  }

  List<List<dynamic>> financialStatements({
    String which = 'Both',
    String period = 'All time',
    String cur = 'SAR',
  }) {
    final tAll = tally();
    if (tAll.isEmpty) {
      throw const CalcException(CalcError.invalid, 'No journal entries yet');
    }
    final fy = period == 'Current fiscal year';
    final startIso =
        fy ? fiscalStartIso(today: clock(), fiscalMonth: fiscalMonth) : null;
    final t = fy ? tally(since: startIso) : tAll;
    final tol = Decimal.parse('0.005');

    Decimal bal(Map<String, List<Decimal>> tt, Account a, int sign) {
      final pair = tt[a.code]!;
      final net = pair[0] - pair[1];
      return sign < 0 ? -net : net;
    }

    List<dynamic> lbl(Account a) => ['{}  {}', a.code, a.name];

    ({
      List<(Account, Decimal)> rev,
      List<(Account, Decimal)> exp,
      Decimal totRev,
      Decimal cogs,
      Decimal other,
      Decimal ni,
    }) pnl(Map<String, List<Decimal>> tt) {
      final accts = sortedAccounts().where((a) => tt.containsKey(a.code));
      final rev = <(Account, Decimal)>[];
      final exp = <(Account, Decimal)>[];
      var totRev = Decimal.zero;
      var cogs = Decimal.zero;
      var other = Decimal.zero;
      for (final a in accts) {
        if (a.type == 'R') {
          final v = bal(tt, a, -1);
          rev.add((a, v));
          totRev += v;
        } else if (a.type == 'X') {
          final v = bal(tt, a, 1);
          exp.add((a, v));
          if (a.code == '5010') {
            cogs += v;
          } else {
            other += v;
          }
        }
      }
      return (
        rev: rev,
        exp: exp,
        totRev: totRev,
        cogs: cogs,
        other: other,
        ni: totRev - cogs - other,
      );
    }

    final rows = <List<dynamic>>[];
    if (which == 'Both' || which == 'Income statement') {
      final p = pnl(t);
      rows.add(['Income statement', '']);
      if (fy && startIso != null) {
        rows.add(['Fiscal year from', fdate(startIso)]);
      }
      for (final (a, x) in p.rev) {
        rows.add([lbl(a), moneyDecimal(x, cur: cur)]);
      }
      rows.add(['Total revenue', moneyDecimal(p.totRev, cur: cur)]);
      if (p.cogs != Decimal.zero) {
        rows.add(['Cost of goods sold', moneyDecimal(p.cogs, cur: cur)]);
        rows.add(['Gross profit', moneyDecimal(p.totRev - p.cogs, cur: cur)]);
      }
      for (final (a, x) in p.exp) {
        if (a.code != '5010') {
          rows.add([lbl(a), moneyDecimal(x, cur: cur)]);
        }
      }
      rows.add(['Total expenses', moneyDecimal(p.cogs + p.other, cur: cur)]);
      rows.add(['Net income', moneyDecimal(p.ni, cur: cur), which != 'Both']);
    }

    if (which == 'Both' || which == 'Balance sheet') {
      final niAll = pnl(tAll).ni;
      final accts = sortedAccounts().where((a) => tAll.containsKey(a.code));
      final ass = <(Account, Decimal)>[];
      final lia = <(Account, Decimal)>[];
      final eqa = <(Account, Decimal)>[];
      var ta = Decimal.zero;
      var tl = Decimal.zero;
      var teBase = Decimal.zero;

      for (final a in accts) {
        if (a.type == 'A') {
          final v = bal(tAll, a, 1);
          ass.add((a, v));
          ta += v;
        } else if (a.type == 'L') {
          final v = bal(tAll, a, -1);
          lia.add((a, v));
          tl += v;
        } else if (a.type == 'E') {
          final v = bal(tAll, a, -1);
          eqa.add((a, v));
          teBase += v;
        }
      }
      final te = teBase + niAll;

      rows.add(['Balance sheet', '']);
      rows.add(['Assets', '']);
      for (final (a, x) in ass) {
        rows.add([lbl(a), moneyDecimal(x, cur: cur)]);
      }
      rows.add(['Total assets', moneyDecimal(ta, cur: cur), true]);
      rows.add(['Liabilities', '']);
      for (final (a, x) in lia) {
        rows.add([lbl(a), moneyDecimal(x, cur: cur)]);
      }
      rows.add(['Total liabilities', moneyDecimal(tl, cur: cur)]);
      rows.add(['Equity', '']);
      for (final (a, x) in eqa) {
        rows.add([lbl(a), moneyDecimal(x, cur: cur)]);
      }
      rows.add(['Net income', moneyDecimal(niAll, cur: cur)]);
      rows.add(['Total equity', moneyDecimal(te, cur: cur)]);
      rows.add(['Total liabilities & equity', moneyDecimal(tl + te, cur: cur)]);
      rows.add([
        'Status',
        (ta - tl - te).abs() < tol ? ['Balanced'] : ['Not balanced'],
      ]);
    }

    return rows;
  }
}
