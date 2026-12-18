import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

/// The search the journal screen used before phase 7 (plain lower-case
/// substring), kept here only as the comparison baseline.
List<int> _legacy(AccountingBooks books, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return [for (final e in books.entries) e.id];
  return [
    for (final e in books.entries)
      if (e.desc.toLowerCase().contains(q) ||
          e.date.contains(q) ||
          e.lines.any((l) =>
              l.code.contains(q) ||
              (books.accountByCode(l.code)?.name.toLowerCase().contains(q) ??
                  false)))
        e.id
  ];
}

List<int> _ids(List<JournalEntry> es) => [for (final e in es) e.id];

void _post(AccountingBooks b, String date, String desc, num amt, String dr,
    String cr) {
  final a = Decimal.parse(amt.toString());
  b.postEntry(date: date, desc: desc, lines: [
    JournalLine(code: dr, debit: a, credit: Decimal.zero),
    JournalLine(code: cr, debit: Decimal.zero, credit: a),
  ]);
}

AccountingBooks _books() {
  final b = AccountingBooks.withDefaults();
  _post(b, '2026-12-05', 'دفع إيجار المحل لشهر ديسمبر', 1500, '5100', '1010'); // 1
  _post(b, '2026-12-07', 'سداد فاتورة كهرباء', 350, '5120', '1010'); // 2
  _post(b, '2026-11-20', 'حملة تَسْوِيق', 800, '5140', '1020'); // 3
  _post(b, '2026-11-02', 'Cash sales', 4250, '1010', '4010'); // 4
  return b;
}

void main() {
  group('LocalSearch vs the previous substring search', () {
    final b = _books();
    // query → entries that should be found
    final cases = <String, List<int>>{
      'ايجار': [1], // typed without the hamza
      'فاتوره': [2], // ة typed as ه
      'ديسمبر ايجار': [1], // words in another order
      'تسويق': [3], // entry has diacritics
      '٢٠٢٦-١٢': [1, 2], // Arabic-Indic digits
      '1500': [1], // by amount
      '١٥٠٠': [1], // by amount, Arabic-Indic digits
      'RENT': [1], // account name, any case
      'راتب': [], // nothing matches
    };

    test('every query returns exactly the expected entries', () {
      cases.forEach((q, want) {
        expect(_ids(LocalSearch.searchEntries(b, q)), want, reason: q);
      });
    });

    test('documented improvement: recall of the old search on the same cases',
        () {
      var expected = 0, legacyHit = 0, newHit = 0;
      cases.forEach((q, want) {
        expected += want.length;
        final old = _legacy(b, q).toSet();
        final now = _ids(LocalSearch.searchEntries(b, q)).toSet();
        legacyHit += want.where(old.contains).length;
        newHit += want.where(now.contains).length;
        // never worse than before on any case
        expect(now.containsAll(old.intersection(want.toSet())), isTrue,
            reason: q);
      });
      expect(newHit, expected);
      expect(legacyHit, lessThan(expected));
      // The old search only handled 'RENT' (case-insensitive Latin);
      // it missed the other 8 expected entries.
      expect(legacyHit, 1);
    });

    test('empty / blank query returns everything', () {
      expect(LocalSearch.searchEntries(b, '').length, 4);
      expect(LocalSearch.searchEntries(b, '   ').length, 4);
    });
  });

  group('accounts', () {
    final accts = AccountingBooks.withDefaults().accounts;
    test('by code and by name, normalized', () {
      expect(
          LocalSearch.searchAccounts(accts, '5120').map((a) => a.code), ['5120']);
      expect(
          LocalSearch.searchAccounts(accts, 'UTILITIES').map((a) => a.code),
          contains('5120'));
      expect(LocalSearch.searchAccounts(accts, '').length, accts.length);
    });
  });

  test('smoke: 20 000 entries are searched well under 3 s', () {
    final b = AccountingBooks.withDefaults();
    for (var i = 1; i <= 20000; i++) {
      final a = Decimal.fromInt(100 + i % 50);
      b.entries.add(JournalEntry(
        id: i,
        date: '2026-12-${(1 + i % 28).toString().padLeft(2, '0')}',
        desc: i % 1000 == 0 ? 'دفع إيجار المحل' : 'مصروف عام $i',
        lines: [
          JournalLine(code: '5150', debit: a, credit: Decimal.zero),
          JournalLine(code: '1010', debit: Decimal.zero, credit: a),
        ],
      ));
    }
    final sw = Stopwatch()..start();
    final r = LocalSearch.searchEntries(b, 'ايجار');
    sw.stop();
    expect(r.length, 20);
    expect(sw.elapsedMilliseconds, lessThan(3000));
  });
}
