import 'package:bayan_pro/data/app_database.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';

// Test-only: v1 ships no FTS index (see LocalSearch), so the probe lives with
// the test instead of in app/lib. Move it back if an FTS index is ever adopted.
/// Runtime check for SQLite FTS5 (spec §8.3: "do not assume FTS5 exists just
/// because SQLite is used"). Creates and drops a temporary virtual table; it
/// never touches company data and never throws.
///
/// v1 does not build any FTS index (see `LocalSearch`); this probe exists so
/// that the decision can be revisited on real devices with a measured answer.
class Fts5Probe {
  Fts5Probe._();

  /// Result of [run].
  static Future<Fts5Result> run(GeneratedDatabase db) async {
    try {
      await db.customStatement(
          'CREATE VIRTUAL TABLE temp.__bayan_fts5_probe USING fts5(t, tokenize = "unicode61 remove_diacritics 2")');
      try {
        await db.customStatement(
            "INSERT INTO temp.__bayan_fts5_probe(t) VALUES ('دفع إيجار المحل'), ('Office rent')");
        final ar = await db.customSelect(
            "SELECT COUNT(*) AS c FROM temp.__bayan_fts5_probe WHERE __bayan_fts5_probe MATCH 'إيجار'").getSingle();
        final en = await db.customSelect(
            "SELECT COUNT(*) AS c FROM temp.__bayan_fts5_probe WHERE __bayan_fts5_probe MATCH 'rent'").getSingle();
        final ver = await db.customSelect('SELECT sqlite_version() AS v').getSingle();
        return Fts5Result(
          available: true,
          sqliteVersion: ver.read<String>('v'),
          matchesArabicWord: ar.read<int>('c') == 1,
          matchesLatinWord: en.read<int>('c') == 1,
        );
      } finally {
        await db.customStatement('DROP TABLE IF EXISTS temp.__bayan_fts5_probe');
      }
    } catch (e) {
      return Fts5Result(available: false, error: e.toString());
    }
  }
}

class Fts5Result {
  final bool available;
  final String? sqliteVersion;

  /// unicode61 tokenizes Arabic words; true when an exact-word MATCH worked.
  final bool matchesArabicWord;
  final bool matchesLatinWord;
  final String? error;

  const Fts5Result({
    required this.available,
    this.sqliteVersion,
    this.matchesArabicWord = false,
    this.matchesLatinWord = false,
    this.error,
  });

  /// Note: FTS5's unicode61 does NOT fold alef/ya/ta-marbuta variants or
  /// Arabic-Indic digits, so even with FTS5 the query must go through
  /// `SmartTextTools.normalize` and the indexed text must be stored normalized.
  @override
  String toString() =>
      'Fts5Result(available: $available, sqlite: $sqliteVersion, ar: $matchesArabicWord, en: $matchesLatinWord, error: $error)';
}

void main() {
  test('FTS5 probe never throws, leaves no table behind, and reports what it found', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final r = await Fts5Probe.run(db);
    // ignore: avoid_print
    print('FTS5 probe on this runtime: $r');
    if (r.available) {
      expect(r.sqliteVersion, isNotNull);
      expect(r.matchesLatinWord, isTrue);
      // unicode61 with remove_diacritics: exact Arabic word incl. hamza matches.
      expect(r.matchesArabicWord, isTrue);
    } else {
      expect(r.error, isNotNull);
    }
    final left = await db.customSelect(
        "SELECT COUNT(*) AS c FROM sqlite_temp_master WHERE name LIKE '__bayan_fts5_probe%'").getSingle();
    expect(left.read<int>('c'), 0);
  });
}
