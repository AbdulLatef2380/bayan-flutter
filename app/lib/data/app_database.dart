import 'dart:convert';
import 'dart:io';

import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppDatabase extends GeneratedDatabase {
  AppDatabase(super.e);

  factory AppDatabase.openDefault() {
    return AppDatabase(
      LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, 'bayan_pro.sqlite'));
        return NativeDatabase.createInBackground(file);
      }),
    );
  }

  factory AppDatabase.inMemory() => AppDatabase(NativeDatabase.memory());

  @override
  int get schemaVersion => 2;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await customStatement('''
            CREATE TABLE IF NOT EXISTS app_settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS accounts (
              code TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              type TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS journal_entries (
              id INTEGER PRIMARY KEY,
              entry_date TEXT NOT NULL,
              description TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS journal_lines (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              entry_id INTEGER NOT NULL,
              account_code TEXT NOT NULL,
              debit TEXT NOT NULL,
              credit TEXT NOT NULL,
              FOREIGN KEY (entry_id) REFERENCES journal_entries(id) ON DELETE CASCADE
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS debts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              party TEXT NOT NULL,
              kind TEXT NOT NULL,
              amount REAL NOT NULL,
              note TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS invoices (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              customer TEXT NOT NULL,
              items_json TEXT NOT NULL,
              disc_val REAL NOT NULL,
              disc_mode TEXT NOT NULL,
              tax_rate REAL NOT NULL,
              total REAL NOT NULL,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS bank_notices (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              platform TEXT NOT NULL,
              direction TEXT NOT NULL,
              amount REAL NOT NULL,
              ref TEXT NOT NULL,
              party TEXT NOT NULL,
              notice_date TEXT NOT NULL,
              acct_code TEXT NOT NULL,
              acct_name TEXT NOT NULL,
              confidence INTEGER NOT NULL,
              raw_text TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS tape_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              op TEXT NOT NULL,
              val TEXT NOT NULL,
              rate REAL NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS calc_history (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              expr TEXT NOT NULL,
              result TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
          ''');

          await customStatement('''
            CREATE TABLE IF NOT EXISTS receipts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              file_path TEXT NOT NULL,
              note TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
          ''');

          await _seedDefaultAccounts();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await customStatement('''
              CREATE TABLE IF NOT EXISTS receipts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                file_path TEXT NOT NULL,
                note TEXT NOT NULL,
                created_at TEXT NOT NULL
              );
            ''');
          }
        },
      );

  Future<void> _seedDefaultAccounts() async {
    final existing = await customSelect('SELECT COUNT(*) AS c FROM accounts').getSingle();
    if (existing.read<int>('c') == 0) {
      for (final row in defaultChart) {
        await customInsert(
          'INSERT OR IGNORE INTO accounts (code, name, type) VALUES (?, ?, ?)',
          variables: [
            Variable.withString(row[0]),
            Variable.withString(row[1]),
            Variable.withString(row[2]),
          ],
        );
      }
    }
  }

  // ---- Settings ----
  Future<Map<String, String>> loadAllSettings() async {
    final rows = await customSelect('SELECT key, value FROM app_settings').get();
    return {for (final r in rows) r.read<String>('key'): r.read<String>('value')};
  }

  Future<void> setSetting(String key, String value) async {
    await customInsert(
      'INSERT INTO app_settings (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      variables: [Variable.withString(key), Variable.withString(value)],
    );
  }

  // ---- Accounting Books ----
  Future<AccountingBooks> loadAccountingBooks({
    int fiscalMonth = 1,
    DateTime Function()? clock,
  }) async {
    final accRows = await customSelect(
      'SELECT code, name, type FROM accounts ORDER BY code ASC',
    ).get();
    final accounts = accRows.isEmpty
        ? defaultChart
            .map((r) => Account(code: r[0], name: r[1], type: r[2]))
            .toList()
        : accRows
            .map(
              (r) => Account(
                code: r.read<String>('code'),
                name: r.read<String>('name'),
                type: r.read<String>('type'),
              ),
            )
            .toList();

    final entryRows = await customSelect(
      'SELECT id, entry_date, description FROM journal_entries ORDER BY id ASC',
    ).get();
    final lineRows = await customSelect(
      'SELECT entry_id, account_code, debit, credit FROM journal_lines ORDER BY id ASC',
    ).get();

    final linesByEntry = <int, List<JournalLine>>{};
    for (final l in lineRows) {
      final eid = l.read<int>('entry_id');
      linesByEntry.putIfAbsent(eid, () => []).add(
            JournalLine(
              code: l.read<String>('account_code'),
              debit: Decimal.parse(l.read<String>('debit')),
              credit: Decimal.parse(l.read<String>('credit')),
            ),
          );
    }

    var maxId = 0;
    final entries = <JournalEntry>[];
    for (final e in entryRows) {
      final id = e.read<int>('id');
      if (id > maxId) maxId = id;
      entries.add(
        JournalEntry(
          id: id,
          date: e.read<String>('entry_date'),
          desc: e.read<String>('description'),
          lines: linesByEntry[id] ?? const [],
        ),
      );
    }

    final seqRow = await customSelect(
      "SELECT value FROM app_settings WHERE key = 'books_seq'",
    ).getSingleOrNull();
    final storedSeq = seqRow != null ? int.tryParse(seqRow.read<String>('value')) : null;
    final seq = storedSeq != null && storedSeq > maxId ? storedSeq : maxId + 1;

    return AccountingBooks(
      accounts: accounts,
      entries: entries,
      seq: seq,
      fiscalMonth: fiscalMonth,
      clock: clock,
    );
  }

  Future<void> saveAccount(Account acc) async {
    await customInsert(
      'INSERT INTO accounts (code, name, type) VALUES (?, ?, ?) '
      'ON CONFLICT(code) DO UPDATE SET name = excluded.name, type = excluded.type',
      variables: [
        Variable.withString(acc.code),
        Variable.withString(acc.name),
        Variable.withString(acc.type),
      ],
    );
  }

  Future<void> deleteAccount(String code) async {
    await customUpdate(
      'DELETE FROM accounts WHERE code = ?',
      variables: [Variable.withString(code)],
    );
  }

  Future<void> insertJournalEntry(JournalEntry e, int nextSeq) async {
    await transaction(() async {
      await customInsert(
        'INSERT INTO journal_entries (id, entry_date, description) VALUES (?, ?, ?)',
        variables: [
          Variable.withInt(e.id),
          Variable.withString(e.date),
          Variable.withString(e.desc),
        ],
      );
      for (final l in e.lines) {
        await customInsert(
          'INSERT INTO journal_lines (entry_id, account_code, debit, credit) VALUES (?, ?, ?, ?)',
          variables: [
            Variable.withInt(e.id),
            Variable.withString(l.code),
            Variable.withString(l.debit.toString()),
            Variable.withString(l.credit.toString()),
          ],
        );
      }
      await setSetting('books_seq', nextSeq.toString());
    });
  }

  Future<void> deleteJournalEntry(int id) async {
    await transaction(() async {
      await customUpdate(
        'DELETE FROM journal_lines WHERE entry_id = ?',
        variables: [Variable.withInt(id)],
      );
      await customUpdate(
        'DELETE FROM journal_entries WHERE id = ?',
        variables: [Variable.withInt(id)],
      );
    });
  }

  // ---- Tape ----
  Future<List<Map<String, dynamic>>> loadTapeItems() async {
    final rows = await customSelect('SELECT op, val, rate FROM tape_items ORDER BY id ASC').get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'op': r.read<String>('op'),
            'val': r.read<String>('val'),
            'rate': r.read<double>('rate'),
          },
        )
        .toList();
  }

  Future<void> replaceTapeItems(List<Map<String, dynamic>> items) async {
    await transaction(() async {
      await customUpdate('DELETE FROM tape_items');
      for (final it in items) {
        await customInsert(
          'INSERT INTO tape_items (op, val, rate) VALUES (?, ?, ?)',
          variables: [
            Variable.withString((it['op'] ?? '+').toString()),
            Variable.withString((it['val'] ?? '0').toString()),
            Variable.withReal(((it['rate'] as num?) ?? 15.0).toDouble()),
          ],
        );
      }
    });
  }

  // ---- Debts ----
  Future<List<Map<String, dynamic>>> loadDebts() async {
    final rows = await customSelect(
      'SELECT id, party, kind, amount, note, created_at FROM debts ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'party': r.read<String>('party'),
            'kind': r.read<String>('kind'),
            'amount': r.read<double>('amount'),
            'note': r.read<String>('note'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<void> addDebt({
    required String party,
    required String kind,
    required double amount,
    String note = '',
    String? createdAt,
  }) async {
    await customInsert(
      'INSERT INTO debts (party, kind, amount, note, created_at) VALUES (?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(party),
        Variable.withString(kind),
        Variable.withReal(amount),
        Variable.withString(note),
        Variable.withString(
          createdAt ?? DateTime.now().toIso8601String().substring(0, 10),
        ),
      ],
    );
  }

  Future<void> deleteDebt(int id) async {
    await customUpdate('DELETE FROM debts WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  // ---- Invoices ----
  Future<List<Map<String, dynamic>>> loadInvoices() async {
    final rows = await customSelect(
      'SELECT id, customer, items_json, disc_val, disc_mode, tax_rate, total, created_at '
      'FROM invoices ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'customer': r.read<String>('customer'),
            'items': jsonDecode(r.read<String>('items_json')),
            'disc_val': r.read<double>('disc_val'),
            'disc_mode': r.read<String>('disc_mode'),
            'tax_rate': r.read<double>('tax_rate'),
            'total': r.read<double>('total'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<void> addInvoice({
    required String customer,
    required List<List<dynamic>> items,
    required double discVal,
    required String discMode,
    required double taxRate,
    required double total,
    String? createdAt,
  }) async {
    await customInsert(
      'INSERT INTO invoices (customer, items_json, disc_val, disc_mode, tax_rate, total, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(customer),
        Variable.withString(jsonEncode(items)),
        Variable.withReal(discVal),
        Variable.withString(discMode),
        Variable.withReal(taxRate),
        Variable.withReal(total),
        Variable.withString(
          createdAt ?? DateTime.now().toIso8601String().substring(0, 10),
        ),
      ],
    );
  }

  // ---- Bank Notices ----
  Future<List<Map<String, dynamic>>> loadBankNotices() async {
    final rows = await customSelect(
      'SELECT id, platform, direction, amount, ref, party, notice_date, acct_code, acct_name, confidence, raw_text '
      'FROM bank_notices ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'platform': r.read<String>('platform'),
            'direction': r.read<String>('direction'),
            'amount': r.read<double>('amount'),
            'ref': r.read<String>('ref'),
            'party': r.read<String>('party'),
            'date': r.read<String>('notice_date'),
            'acct_code': r.read<String>('acct_code'),
            'acct_name': r.read<String>('acct_name'),
            'confidence': r.read<int>('confidence'),
            'raw': r.read<String>('raw_text'),
          },
        )
        .toList();
  }

  Future<void> addBankNotice(Map<String, dynamic> n) async {
    await customInsert(
      'INSERT INTO bank_notices (platform, direction, amount, ref, party, notice_date, acct_code, acct_name, confidence, raw_text) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString((n['platform'] ?? 'Bank Transfer').toString()),
        Variable.withString((n['direction'] ?? 'out').toString()),
        Variable.withReal(((n['amount'] as num?) ?? 0.0).toDouble()),
        Variable.withString((n['ref'] ?? '').toString()),
        Variable.withString((n['party'] ?? '').toString()),
        Variable.withString((n['date'] ?? '').toString()),
        Variable.withString((n['acct_code'] ?? '5150').toString()),
        Variable.withString((n['acct_name'] ?? 'Other expenses').toString()),
        Variable.withInt(((n['confidence'] as num?) ?? 72).toInt()),
        Variable.withString((n['raw'] ?? '').toString()),
      ],
    );
  }

  // ---- History ----
  Future<List<(String, String)>> loadHistory() async {
    final rows = await customSelect(
      'SELECT expr, result FROM calc_history ORDER BY id DESC LIMIT 100',
    ).get();
    return rows
        .map((r) => (r.read<String>('expr'), r.read<String>('result')))
        .toList();
  }

  Future<void> addHistory(String expr, String result) async {
    await customInsert(
      'INSERT INTO calc_history (expr, result, created_at) VALUES (?, ?, ?)',
      variables: [
        Variable.withString(expr),
        Variable.withString(result),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  Future<void> clearHistory() async {
    await customUpdate('DELETE FROM calc_history');
  }

  // ---- Receipts ----
  Future<List<Map<String, dynamic>>> loadReceipts() async {
    final rows = await customSelect(
      'SELECT id, file_path, note, created_at FROM receipts ORDER BY id DESC',
    ).get();
    return rows
        .map((r) => {
              'id': r.read<int>('id'),
              'file_path': r.read<String>('file_path'),
              'note': r.read<String>('note'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<void> addReceipt(String filePath, String note) async {
    await customInsert(
      'INSERT INTO receipts (file_path, note, created_at) VALUES (?, ?, ?)',
      variables: [
        Variable.withString(filePath),
        Variable.withString(note),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  Future<void> deleteReceipt(int id) async {
    await customUpdate(
      'DELETE FROM receipts WHERE id = ?',
      variables: [Variable.withInt(id)],
    );
  }

  // ---- Data Reset ----
  Future<void> freshBooks() async {
    await customUpdate('DELETE FROM journal_entries');
    await customUpdate('DELETE FROM accounts');
    await _seedDefaultAccounts();
  }

  Future<void> eraseAllData() async {
    await customUpdate('DELETE FROM journal_entries');
    await customUpdate('DELETE FROM accounts');
    await customUpdate('DELETE FROM debts');
    await customUpdate('DELETE FROM invoices');
    await customUpdate('DELETE FROM bank_notices');
    await customUpdate('DELETE FROM tape_items');
    await customUpdate('DELETE FROM calc_history');
    await customUpdate('DELETE FROM receipts');
    await customUpdate('DELETE FROM settings');
    await _seedDefaultAccounts();
  }
}
