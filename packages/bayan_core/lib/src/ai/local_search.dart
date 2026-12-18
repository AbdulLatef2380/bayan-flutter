import '../accounting_books.dart';
import '../smart_ai_text.dart';

/// Local text search over journal entries and accounts (spec §8.3, phase 7).
///
/// Pure Dart, no index, no network. Query and haystack go through the same
/// versioned normalizer ([SmartTextTools.normalize]) so that:
///  * Arabic-Indic (٣) and Persian (۳) digits match ASCII digits;
///  * alef forms (أ إ آ → ا), ى → ي, ة → ه, diacritics and tatweel are ignored;
///  * case is ignored.
/// Every whitespace-separated query token must occur (as a substring) in the
/// searched text — "إيجار ديسمبر" finds an entry containing both words in any
/// order. Entries can also be found by date, account code/name and amount.
///
/// SQLite FTS5 is deliberately *not* used in v1: this is linear in the number
/// of entries (see the 20 000-entry smoke test) and keeps the search consistent
/// with the in-memory books. FTS5 is only worth adding if profiling on real
/// books says otherwise; the app ships a runtime probe for that decision.
class LocalSearch {
  LocalSearch._();

  /// Normalized, de-duplicated query tokens; empty when nothing searchable.
  static List<String> tokens(String query) {
    final n = SmartTextTools.normalize(query, maxLen: 200);
    if (n.isEmpty) return const [];
    return n.split(' ').where((t) => t.isNotEmpty).toSet().toList();
  }

  static bool _all(List<String> toks, String haystack) {
    for (final t in toks) {
      if (!haystack.contains(t)) return false;
    }
    return true;
  }

  /// Text a journal entry is searched by (already normalized).
  static String entryHaystack(JournalEntry e, AccountingBooks books) {
    final b = StringBuffer()
      ..write(e.id)
      ..write(' ')
      ..write(e.date)
      ..write(' ')
      ..write(e.desc);
    for (final l in e.lines) {
      b
        ..write(' ')
        ..write(l.code)
        ..write(' ')
        ..write(books.accountByCode(l.code)?.name ?? '')
        ..write(' ')
        ..write(l.debit > l.credit ? l.debit : l.credit);
    }
    return SmartTextTools.normalize(b.toString(), maxLen: 5000);
  }

  static List<JournalEntry> searchEntries(
      AccountingBooks books, String query) {
    final toks = tokens(query);
    if (toks.isEmpty) return books.entries;
    return books.entries
        .where((e) => _all(toks, entryHaystack(e, books)))
        .toList();
  }

  static List<Account> searchAccounts(List<Account> accounts, String query) {
    final toks = tokens(query);
    if (toks.isEmpty) return accounts;
    return accounts
        .where((a) => _all(
            toks, SmartTextTools.normalize('${a.code} ${a.name}', maxLen: 500)))
        .toList();
  }
}
