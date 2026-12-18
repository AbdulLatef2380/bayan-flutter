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

  factory AppDatabase.openDefault() => AppDatabase.openFile('bayan_pro.sqlite');

  factory AppDatabase.openFile(String fileName) {
    final base = p.basename(fileName).replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final safeName = (base.isEmpty || base == '.' || base == '..') ? 'bayan_pro.sqlite' : base;
    return AppDatabase(
      LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, safeName));
        return NativeDatabase.createInBackground(file);
      }),
    );
  }

  factory AppDatabase.inMemory() => AppDatabase(NativeDatabase.memory());

  @override
  int get schemaVersion => 8;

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
              description TEXT NOT NULL,
              currency TEXT NOT NULL DEFAULT '',
              fx_rate REAL NOT NULL DEFAULT 1.0,
              is_reversal INTEGER NOT NULL DEFAULT 0
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS journal_lines (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              entry_id INTEGER NOT NULL,
              account_code TEXT NOT NULL,
              debit TEXT NOT NULL,
              credit TEXT NOT NULL,
              cost_center TEXT NOT NULL DEFAULT '',
              currency TEXT NOT NULL DEFAULT '',
              fx_rate REAL NOT NULL DEFAULT 1.0,
              foreign_amount REAL NOT NULL DEFAULT 0.0,
              FOREIGN KEY (entry_id) REFERENCES journal_entries(id) ON DELETE CASCADE
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS parties (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              kind TEXT NOT NULL,
              phone TEXT NOT NULL DEFAULT '',
              email TEXT NOT NULL DEFAULT '',
              tax_id TEXT NOT NULL DEFAULT '',
              address TEXT NOT NULL DEFAULT '',
              account_code TEXT NOT NULL DEFAULT '1100',
              opening_balance REAL NOT NULL DEFAULT 0,
              notes TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS debts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              party_id INTEGER,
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
              party_id INTEGER,
              customer TEXT NOT NULL,
              doc_type TEXT NOT NULL DEFAULT 'sale',
              pay_mode TEXT NOT NULL DEFAULT 'credit',
              items_json TEXT NOT NULL,
              disc_val REAL NOT NULL,
              disc_mode TEXT NOT NULL,
              tax_rate REAL NOT NULL,
              invoice_number TEXT NOT NULL DEFAULT '',
              tax_category TEXT NOT NULL DEFAULT 'standard',
              total REAL NOT NULL,
              journal_entry_id INTEGER,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS vouchers (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              kind TEXT NOT NULL,
              party_id INTEGER,
              party_name TEXT NOT NULL,
              amount REAL NOT NULL,
              pay_account TEXT NOT NULL DEFAULT '1010',
              note TEXT NOT NULL DEFAULT '',
              journal_entry_id INTEGER,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              sku TEXT NOT NULL DEFAULT '',
              name TEXT NOT NULL,
              unit TEXT NOT NULL DEFAULT 'pcs',
              cost_price REAL NOT NULL DEFAULT 0,
              sale_price REAL NOT NULL DEFAULT 0,
              qty_on_hand REAL NOT NULL DEFAULT 0,
              min_stock REAL NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS barcode_scan_history (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              barcode TEXT NOT NULL,
              item_id INTEGER,
              item_name TEXT NOT NULL DEFAULT '',
              source TEXT NOT NULL DEFAULT 'camera',
              company_id TEXT NOT NULL DEFAULT 'default',
              scanned_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS stock_movements (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              item_id INTEGER NOT NULL,
              doc_type TEXT NOT NULL,
              doc_id INTEGER NOT NULL DEFAULT 0,
              qty_delta REAL NOT NULL,
              unit_cost REAL NOT NULL,
              total_cost REAL NOT NULL,
              note TEXT NOT NULL DEFAULT '',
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
              entry_id INTEGER,
              file_path TEXT NOT NULL,
              note TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
          ''');

          await customStatement('''
            CREATE TABLE IF NOT EXISTS fiscal_periods (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              start_date TEXT NOT NULL,
              end_date TEXT NOT NULL,
              is_closed INTEGER NOT NULL DEFAULT 0,
              closed_at TEXT NOT NULL DEFAULT '',
              closing_entry_id INTEGER
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS app_users (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              role TEXT NOT NULL DEFAULT 'owner',
              is_active INTEGER NOT NULL DEFAULT 1,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS audit_logs (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              actor_name TEXT NOT NULL,
              actor_role TEXT NOT NULL,
              action TEXT NOT NULL,
              entity_type TEXT NOT NULL,
              entity_id TEXT NOT NULL DEFAULT '',
              details TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS bank_statement_lines (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              stmt_date TEXT NOT NULL,
              description TEXT NOT NULL,
              reference TEXT NOT NULL DEFAULT '',
              amount REAL NOT NULL,
              direction TEXT NOT NULL DEFAULT 'in',
              matched_entry_id INTEGER,
              status TEXT NOT NULL DEFAULT 'unmatched',
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS tax_returns (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              period_name TEXT NOT NULL,
              from_date TEXT NOT NULL,
              to_date TEXT NOT NULL,
              output_vat REAL NOT NULL DEFAULT 0,
              input_vat REAL NOT NULL DEFAULT 0,
              zero_rated_sales REAL NOT NULL DEFAULT 0,
              exempt_sales REAL NOT NULL DEFAULT 0,
              net_vat_due REAL NOT NULL DEFAULT 0,
              zakat_base REAL NOT NULL DEFAULT 0,
              zakat_due REAL NOT NULL DEFAULT 0,
              status TEXT NOT NULL DEFAULT 'filed',
              journal_entry_id INTEGER,
              created_at TEXT NOT NULL
            );
          ''');

          await customStatement('''
            CREATE TABLE IF NOT EXISTS fixed_assets (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              asset_code TEXT NOT NULL DEFAULT '',
              name TEXT NOT NULL,
              purchase_date TEXT NOT NULL,
              cost REAL NOT NULL DEFAULT 0,
              salvage_value REAL NOT NULL DEFAULT 0,
              useful_life_months INTEGER NOT NULL DEFAULT 60,
              method TEXT NOT NULL DEFAULT 'straight_line',
              accumulated_dep REAL NOT NULL DEFAULT 0,
              last_dep_date TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS budgets (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              account_code TEXT NOT NULL,
              period_name TEXT NOT NULL,
              from_date TEXT NOT NULL,
              to_date TEXT NOT NULL,
              planned_amount REAL NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS recurring_entries (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              kind TEXT NOT NULL DEFAULT 'recurring',
              frequency TEXT NOT NULL DEFAULT 'monthly',
              next_run_date TEXT NOT NULL,
              lines_json TEXT NOT NULL,
              is_active INTEGER NOT NULL DEFAULT 1,
              last_run_date TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS employees (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              role TEXT NOT NULL DEFAULT '',
              base_salary REAL NOT NULL DEFAULT 0,
              allowances REAL NOT NULL DEFAULT 0,
              advance_balance REAL NOT NULL DEFAULT 0,
              default_deduction REAL NOT NULL DEFAULT 0,
              is_active INTEGER NOT NULL DEFAULT 1,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS payroll_runs (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              period_name TEXT NOT NULL,
              run_date TEXT NOT NULL,
              gross_pay REAL NOT NULL DEFAULT 0,
              advances_deducted REAL NOT NULL DEFAULT 0,
              other_deductions REAL NOT NULL DEFAULT 0,
              net_pay REAL NOT NULL DEFAULT 0,
              pay_account TEXT NOT NULL DEFAULT '1020',
              journal_entry_id INTEGER
            );
          ''');

          await _createAiTables();

          await _seedDefaultAccounts();
          await _seedDefaultOwner();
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
          if (from < 3) {
            await customStatement('''
              CREATE TABLE IF NOT EXISTS parties (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                kind TEXT NOT NULL,
                phone TEXT NOT NULL DEFAULT '',
                email TEXT NOT NULL DEFAULT '',
                tax_id TEXT NOT NULL DEFAULT '',
                address TEXT NOT NULL DEFAULT '',
                account_code TEXT NOT NULL DEFAULT '1100',
                opening_balance REAL NOT NULL DEFAULT 0,
                notes TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
              );
            ''');
            await _ensureColumn('debts', 'party_id', 'INTEGER');
            await _ensureColumn('invoices', 'party_id', 'INTEGER');
          }
          if (from < 4) {
            await _ensureColumn('invoices', 'doc_type', "TEXT NOT NULL DEFAULT 'sale'");
            await _ensureColumn('invoices', 'pay_mode', "TEXT NOT NULL DEFAULT 'credit'");
            await _ensureColumn('invoices', 'journal_entry_id', 'INTEGER');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS vouchers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                kind TEXT NOT NULL,
                party_id INTEGER,
                party_name TEXT NOT NULL,
                amount REAL NOT NULL,
                pay_account TEXT NOT NULL DEFAULT '1010',
                note TEXT NOT NULL DEFAULT '',
                journal_entry_id INTEGER,
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS items (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sku TEXT NOT NULL DEFAULT '',
                name TEXT NOT NULL,
                unit TEXT NOT NULL DEFAULT 'pcs',
                cost_price REAL NOT NULL DEFAULT 0,
                sale_price REAL NOT NULL DEFAULT 0,
                qty_on_hand REAL NOT NULL DEFAULT 0,
                min_stock REAL NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS stock_movements (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                item_id INTEGER NOT NULL,
                doc_type TEXT NOT NULL,
                doc_id INTEGER NOT NULL DEFAULT 0,
                qty_delta REAL NOT NULL,
                unit_cost REAL NOT NULL,
                total_cost REAL NOT NULL,
                note TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
              );
            ''');
          }
          if (from < 5) {
            await _ensureColumn('journal_entries', 'currency', "TEXT NOT NULL DEFAULT ''");
            await _ensureColumn('journal_entries', 'fx_rate', 'REAL NOT NULL DEFAULT 1.0');
            await _ensureColumn('journal_entries', 'is_reversal', 'INTEGER NOT NULL DEFAULT 0');
            await _ensureColumn('journal_lines', 'cost_center', "TEXT NOT NULL DEFAULT ''");
            await _ensureColumn('journal_lines', 'currency', "TEXT NOT NULL DEFAULT ''");
            await _ensureColumn('journal_lines', 'fx_rate', 'REAL NOT NULL DEFAULT 1.0');
            await _ensureColumn('journal_lines', 'foreign_amount', 'REAL NOT NULL DEFAULT 0.0');
            await _ensureColumn('invoices', 'tax_category', "TEXT NOT NULL DEFAULT 'standard'");
            await customStatement('''
              CREATE TABLE IF NOT EXISTS fiscal_periods (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                start_date TEXT NOT NULL,
                end_date TEXT NOT NULL,
                is_closed INTEGER NOT NULL DEFAULT 0,
                closed_at TEXT NOT NULL DEFAULT '',
                closing_entry_id INTEGER
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS app_users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                role TEXT NOT NULL DEFAULT 'owner',
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS audit_logs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                actor_name TEXT NOT NULL,
                actor_role TEXT NOT NULL,
                action TEXT NOT NULL,
                entity_type TEXT NOT NULL,
                entity_id TEXT NOT NULL DEFAULT '',
                details TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS bank_statement_lines (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                stmt_date TEXT NOT NULL,
                description TEXT NOT NULL,
                reference TEXT NOT NULL DEFAULT '',
                amount REAL NOT NULL,
                direction TEXT NOT NULL DEFAULT 'in',
                matched_entry_id INTEGER,
                status TEXT NOT NULL DEFAULT 'unmatched',
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS tax_returns (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                period_name TEXT NOT NULL,
                from_date TEXT NOT NULL,
                to_date TEXT NOT NULL,
                output_vat REAL NOT NULL DEFAULT 0,
                input_vat REAL NOT NULL DEFAULT 0,
                zero_rated_sales REAL NOT NULL DEFAULT 0,
                exempt_sales REAL NOT NULL DEFAULT 0,
                net_vat_due REAL NOT NULL DEFAULT 0,
                zakat_base REAL NOT NULL DEFAULT 0,
                zakat_due REAL NOT NULL DEFAULT 0,
                status TEXT NOT NULL DEFAULT 'filed',
                journal_entry_id INTEGER,
                created_at TEXT NOT NULL
              );
            ''');
            await _seedDefaultAccounts();
            await _seedDefaultOwner();
          }
          if (from < 6) {
            await _ensureColumn('invoices', 'invoice_number', "TEXT NOT NULL DEFAULT ''");
            await _ensureColumn('receipts', 'entry_id', 'INTEGER');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS fixed_assets (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                asset_code TEXT NOT NULL DEFAULT '',
                name TEXT NOT NULL,
                purchase_date TEXT NOT NULL,
                cost REAL NOT NULL DEFAULT 0,
                salvage_value REAL NOT NULL DEFAULT 0,
                useful_life_months INTEGER NOT NULL DEFAULT 60,
                method TEXT NOT NULL DEFAULT 'straight_line',
                accumulated_dep REAL NOT NULL DEFAULT 0,
                last_dep_date TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS budgets (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                account_code TEXT NOT NULL,
                period_name TEXT NOT NULL,
                from_date TEXT NOT NULL,
                to_date TEXT NOT NULL,
                planned_amount REAL NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS recurring_entries (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                kind TEXT NOT NULL DEFAULT 'recurring',
                frequency TEXT NOT NULL DEFAULT 'monthly',
                next_run_date TEXT NOT NULL,
                lines_json TEXT NOT NULL,
                is_active INTEGER NOT NULL DEFAULT 1,
                last_run_date TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS employees (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                role TEXT NOT NULL DEFAULT '',
                base_salary REAL NOT NULL DEFAULT 0,
                allowances REAL NOT NULL DEFAULT 0,
                advance_balance REAL NOT NULL DEFAULT 0,
                default_deduction REAL NOT NULL DEFAULT 0,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL
              );
            ''');
            await customStatement('''
              CREATE TABLE IF NOT EXISTS payroll_runs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                period_name TEXT NOT NULL,
                run_date TEXT NOT NULL,
                gross_pay REAL NOT NULL DEFAULT 0,
                advances_deducted REAL NOT NULL DEFAULT 0,
                other_deductions REAL NOT NULL DEFAULT 0,
                net_pay REAL NOT NULL DEFAULT 0,
                pay_account TEXT NOT NULL DEFAULT '1020',
                journal_entry_id INTEGER
              );
            ''');
          }
          if (from < 7) {
            await customStatement('''
              CREATE TABLE IF NOT EXISTS barcode_scan_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                barcode TEXT NOT NULL,
                item_id INTEGER,
                item_name TEXT NOT NULL DEFAULT '',
                source TEXT NOT NULL DEFAULT 'camera',
                company_id TEXT NOT NULL DEFAULT 'default',
                scanned_at TEXT NOT NULL
              );
            ''');
          }
          if (from < 8) {
            await _createAiTables();
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _ensureColumn(String table, String column, String sqlType) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    final exists = cols.any((r) => r.read<String>('name') == column);
    if (!exists) {
      await customStatement('ALTER TABLE $table ADD COLUMN $column $sqlType');
    }
  }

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

  Future<void> _seedDefaultOwner() async {
    final existing = await customSelect('SELECT COUNT(*) AS c FROM app_users').getSingle();
    if (existing.read<int>('c') == 0) {
      await customInsert(
        'INSERT INTO app_users (name, role, is_active, created_at) VALUES (?, ?, 1, ?)',
        variables: [
          Variable.withString('المالك / Owner'),
          Variable.withString('owner'),
          Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
        ],
      );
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

  Future<String?> getSetting(String key) async {
    final row = await customSelect(
      'SELECT value FROM app_settings WHERE key = ?',
      variables: [Variable.withString(key)],
    ).getSingleOrNull();
    return row?.read<String>('value');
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
      'SELECT id, entry_date, description, currency, fx_rate, is_reversal FROM journal_entries ORDER BY id ASC',
    ).get();
    final lineRows = await customSelect(
      'SELECT entry_id, account_code, debit, credit, cost_center, currency, fx_rate, foreign_amount FROM journal_lines ORDER BY id ASC',
    ).get();

    final linesByEntry = <int, List<JournalLine>>{};
    for (final l in lineRows) {
      final eid = l.read<int>('entry_id');
      linesByEntry.putIfAbsent(eid, () => []).add(
            JournalLine(
              code: l.read<String>('account_code'),
              debit: Decimal.parse(l.read<String>('debit')),
              credit: Decimal.parse(l.read<String>('credit')),
              costCenter: l.read<String>('cost_center'),
              currency: l.read<String>('currency'),
              fxRate: l.read<double>('fx_rate'),
              foreignAmount: l.read<double>('foreign_amount'),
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
          currency: e.read<String>('currency'),
          fxRate: e.read<double>('fx_rate'),
          isReversal: e.read<int>('is_reversal') != 0,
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
        'INSERT INTO journal_entries (id, entry_date, description, currency, fx_rate, is_reversal) VALUES (?, ?, ?, ?, ?, ?)',
        variables: [
          Variable.withInt(e.id),
          Variable.withString(e.date),
          Variable.withString(e.desc),
          Variable.withString(e.currency),
          Variable.withReal(e.fxRate),
          Variable.withInt(e.isReversal ? 1 : 0),
        ],
      );
      for (final l in e.lines) {
        await customInsert(
          'INSERT INTO journal_lines (entry_id, account_code, debit, credit, cost_center, currency, fx_rate, foreign_amount) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          variables: [
            Variable.withInt(e.id),
            Variable.withString(l.code),
            Variable.withString(l.debit.toString()),
            Variable.withString(l.credit.toString()),
            Variable.withString(l.costCenter),
            Variable.withString(l.currency),
            Variable.withReal(l.fxRate),
            Variable.withReal(l.foreignAmount),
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

  // ---- Parties (Customers & Suppliers) ----
  Future<List<Map<String, dynamic>>> loadParties() async {
    final rows = await customSelect(
      'SELECT id, name, kind, phone, email, tax_id, address, account_code, opening_balance, notes, created_at '
      'FROM parties ORDER BY name COLLATE NOCASE ASC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'name': r.read<String>('name'),
            'kind': r.read<String>('kind'),
            'phone': r.read<String>('phone'),
            'email': r.read<String>('email'),
            'tax_id': r.read<String>('tax_id'),
            'address': r.read<String>('address'),
            'account_code': r.read<String>('account_code'),
            'opening_balance': r.read<double>('opening_balance'),
            'notes': r.read<String>('notes'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<int> upsertParty({
    int? id,
    required String name,
    required String kind,
    String phone = '',
    String email = '',
    String taxId = '',
    String address = '',
    String? accountCode,
    double openingBalance = 0,
    String notes = '',
    String? createdAt,
  }) async {
    final acct = accountCode ?? (kind == 'supplier' ? '2010' : '1100');
    final date = createdAt ?? DateTime.now().toIso8601String().substring(0, 10);
    int partyId;
    if (id != null && id > 0) {
      await customUpdate(
        'UPDATE parties SET name=?, kind=?, phone=?, email=?, tax_id=?, address=?, account_code=?, opening_balance=?, notes=? WHERE id=?',
        variables: [
          Variable.withString(name),
          Variable.withString(kind),
          Variable.withString(phone),
          Variable.withString(email),
          Variable.withString(taxId),
          Variable.withString(address),
          Variable.withString(acct),
          Variable.withReal(openingBalance),
          Variable.withString(notes),
          Variable.withInt(id),
        ],
      );
      partyId = id;
    } else {
      partyId = await customInsert(
        'INSERT INTO parties (name, kind, phone, email, tax_id, address, account_code, opening_balance, notes, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        variables: [
          Variable.withString(name),
          Variable.withString(kind),
          Variable.withString(phone),
          Variable.withString(email),
          Variable.withString(taxId),
          Variable.withString(address),
          Variable.withString(acct),
          Variable.withReal(openingBalance),
          Variable.withString(notes),
          Variable.withString(date),
        ],
      );
    }
    // Auto-link any legacy unlinked debts/invoices with matching name
    await customUpdate(
      'UPDATE debts SET party_id = ? WHERE party_id IS NULL AND LOWER(TRIM(party)) = LOWER(TRIM(?))',
      variables: [Variable.withInt(partyId), Variable.withString(name)],
    );
    await customUpdate(
      'UPDATE invoices SET party_id = ? WHERE party_id IS NULL AND LOWER(TRIM(customer)) = LOWER(TRIM(?))',
      variables: [Variable.withInt(partyId), Variable.withString(name)],
    );
    return partyId;
  }

  Future<void> deleteParty(int id) async {
    await customUpdate('UPDATE debts SET party_id = NULL WHERE party_id = ?', variables: [Variable.withInt(id)]);
    await customUpdate('UPDATE invoices SET party_id = NULL WHERE party_id = ?', variables: [Variable.withInt(id)]);
    await customUpdate('DELETE FROM parties WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  // ---- Debts ----
  Future<List<Map<String, dynamic>>> loadDebts() async {
    final rows = await customSelect(
      'SELECT id, party_id, party, kind, amount, note, created_at FROM debts ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'party_id': r.readNullable<int>('party_id'),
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
    int? partyId,
    required String party,
    required String kind,
    required double amount,
    String note = '',
    String? createdAt,
  }) async {
    int? resolvedId = partyId;
    if (resolvedId == null && party.trim().isNotEmpty) {
      final hit = await customSelect(
        'SELECT id FROM parties WHERE LOWER(TRIM(name)) = LOWER(TRIM(?)) LIMIT 1',
        variables: [Variable.withString(party)],
      ).getSingleOrNull();
      resolvedId = hit?.read<int>('id');
    }
    await customInsert(
      'INSERT INTO debts (party_id, party, kind, amount, note, created_at) VALUES (?, ?, ?, ?, ?, ?)',
      variables: [
        resolvedId == null ? const Variable(null) : Variable.withInt(resolvedId),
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

  // ---- Invoices & Commercial Documents ----
  Future<List<Map<String, dynamic>>> loadInvoices() async {
    final rows = await customSelect(
      'SELECT id, party_id, customer, invoice_number, doc_type, pay_mode, items_json, disc_val, disc_mode, tax_rate, tax_category, total, journal_entry_id, created_at '
      'FROM invoices ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'party_id': r.readNullable<int>('party_id'),
            'customer': r.read<String>('customer'),
            'invoice_number': r.read<String>('invoice_number'),
            'doc_type': r.read<String>('doc_type'),
            'pay_mode': r.read<String>('pay_mode'),
            'items': jsonDecode(r.read<String>('items_json')),
            'disc_val': r.read<double>('disc_val'),
            'disc_mode': r.read<String>('disc_mode'),
            'tax_rate': r.read<double>('tax_rate'),
            'tax_category': r.read<String>('tax_category'),
            'total': r.read<double>('total'),
            'journal_entry_id': r.readNullable<int>('journal_entry_id'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<int> addInvoice({
    int? partyId,
    required String customer,
    String invoiceNumber = '',
    String docType = 'sale',
    String payMode = 'credit',
    required List<List<dynamic>> items,
    required double discVal,
    required String discMode,
    required double taxRate,
    String taxCategory = 'standard',
    required double total,
    int? journalEntryId,
    String? createdAt,
  }) async {
    int? resolvedId = partyId;
    if (resolvedId == null && customer.trim().isNotEmpty) {
      final hit = await customSelect(
        'SELECT id FROM parties WHERE LOWER(TRIM(name)) = LOWER(TRIM(?)) LIMIT 1',
        variables: [Variable.withString(customer)],
      ).getSingleOrNull();
      resolvedId = hit?.read<int>('id');
    }
    return customInsert(
      'INSERT INTO invoices (party_id, customer, invoice_number, doc_type, pay_mode, items_json, disc_val, disc_mode, tax_rate, tax_category, total, journal_entry_id, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        resolvedId == null ? const Variable(null) : Variable.withInt(resolvedId),
        Variable.withString(customer),
        Variable.withString(invoiceNumber),
        Variable.withString(docType),
        Variable.withString(payMode),
        Variable.withString(jsonEncode(items)),
        Variable.withReal(discVal),
        Variable.withString(discMode),
        Variable.withReal(taxRate),
        Variable.withString(taxCategory),
        Variable.withReal(total),
        journalEntryId == null ? const Variable(null) : Variable.withInt(journalEntryId),
        Variable.withString(
          createdAt ?? DateTime.now().toIso8601String().substring(0, 10),
        ),
      ],
    );
  }

  // ---- Vouchers (Receipt & Payment) ----
  Future<List<Map<String, dynamic>>> loadVouchers() async {
    final rows = await customSelect(
      'SELECT id, kind, party_id, party_name, amount, pay_account, note, journal_entry_id, created_at '
      'FROM vouchers ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'kind': r.read<String>('kind'),
            'party_id': r.readNullable<int>('party_id'),
            'party_name': r.read<String>('party_name'),
            'amount': r.read<double>('amount'),
            'pay_account': r.read<String>('pay_account'),
            'note': r.read<String>('note'),
            'journal_entry_id': r.readNullable<int>('journal_entry_id'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<int> addVoucher({
    required String kind,
    int? partyId,
    required String partyName,
    required double amount,
    String payAccount = '1010',
    String note = '',
    int? journalEntryId,
    String? createdAt,
  }) async {
    int? resolvedId = partyId;
    if (resolvedId == null && partyName.trim().isNotEmpty) {
      final hit = await customSelect(
        'SELECT id FROM parties WHERE LOWER(TRIM(name)) = LOWER(TRIM(?)) LIMIT 1',
        variables: [Variable.withString(partyName)],
      ).getSingleOrNull();
      resolvedId = hit?.read<int>('id');
    }
    return customInsert(
      'INSERT INTO vouchers (kind, party_id, party_name, amount, pay_account, note, journal_entry_id, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(kind),
        resolvedId == null ? const Variable(null) : Variable.withInt(resolvedId),
        Variable.withString(partyName),
        Variable.withReal(amount),
        Variable.withString(payAccount),
        Variable.withString(note),
        journalEntryId == null ? const Variable(null) : Variable.withInt(journalEntryId),
        Variable.withString(
          createdAt ?? DateTime.now().toIso8601String().substring(0, 10),
        ),
      ],
    );
  }

  Future<void> deleteVoucher(int id) async {
    await customUpdate('DELETE FROM vouchers WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  // ---- Inventory Items & Stock Movements ----
  Future<List<Map<String, dynamic>>> loadItems() async {
    final rows = await customSelect(
      'SELECT id, sku, name, unit, cost_price, sale_price, qty_on_hand, min_stock, created_at '
      'FROM items ORDER BY name COLLATE NOCASE ASC',
    ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'sku': r.read<String>('sku'),
            'name': r.read<String>('name'),
            'unit': r.read<String>('unit'),
            'cost_price': r.read<double>('cost_price'),
            'sale_price': r.read<double>('sale_price'),
            'qty_on_hand': r.read<double>('qty_on_hand'),
            'min_stock': r.read<double>('min_stock'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<int> upsertItem({
    int? id,
    String sku = '',
    required String name,
    String unit = 'pcs',
    double costPrice = 0,
    double salePrice = 0,
    double qtyOnHand = 0,
    double minStock = 0,
    String? createdAt,
  }) async {
    final date = createdAt ?? DateTime.now().toIso8601String().substring(0, 10);
    if (id != null && id > 0) {
      await customUpdate(
        'UPDATE items SET sku=?, name=?, unit=?, cost_price=?, sale_price=?, qty_on_hand=?, min_stock=? WHERE id=?',
        variables: [
          Variable.withString(sku),
          Variable.withString(name),
          Variable.withString(unit),
          Variable.withReal(costPrice),
          Variable.withReal(salePrice),
          Variable.withReal(qtyOnHand),
          Variable.withReal(minStock),
          Variable.withInt(id),
        ],
      );
      return id;
    }
    final newId = await customInsert(
      'INSERT INTO items (sku, name, unit, cost_price, sale_price, qty_on_hand, min_stock, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(sku),
        Variable.withString(name),
        Variable.withString(unit),
        Variable.withReal(costPrice),
        Variable.withReal(salePrice),
        Variable.withReal(qtyOnHand),
        Variable.withReal(minStock),
        Variable.withString(date),
      ],
    );
    if (qtyOnHand > 0) {
      await customInsert(
        'INSERT INTO stock_movements (item_id, doc_type, doc_id, qty_delta, unit_cost, total_cost, note, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        variables: [
          Variable.withInt(newId),
          Variable.withString('opening'),
          Variable.withInt(newId),
          Variable.withReal(qtyOnHand),
          Variable.withReal(costPrice),
          Variable.withReal(qtyOnHand * costPrice),
          Variable.withString('Opening stock'),
          Variable.withString(date),
        ],
      );
    }
    return newId;
  }

  Future<void> deleteItem(int id) async {
    await customUpdate('DELETE FROM stock_movements WHERE item_id = ?', variables: [Variable.withInt(id)]);
    await customUpdate('DELETE FROM items WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  Future<List<Map<String, dynamic>>> loadStockMovements({int? itemId}) async {
    final rows = itemId == null
        ? await customSelect('SELECT * FROM stock_movements ORDER BY id DESC LIMIT 200').get()
        : await customSelect(
            'SELECT * FROM stock_movements WHERE item_id = ? ORDER BY id DESC',
            variables: [Variable.withInt(itemId)],
          ).get();
    return rows
        .map(
          (r) => <String, dynamic>{
            'id': r.read<int>('id'),
            'item_id': r.read<int>('item_id'),
            'doc_type': r.read<String>('doc_type'),
            'doc_id': r.read<int>('doc_id'),
            'qty_delta': r.read<double>('qty_delta'),
            'unit_cost': r.read<double>('unit_cost'),
            'total_cost': r.read<double>('total_cost'),
            'note': r.read<String>('note'),
            'created_at': r.read<String>('created_at'),
          },
        )
        .toList();
  }

  Future<void> recordStockMovement({
    required int itemId,
    required String docType,
    int docId = 0,
    required double qtyDelta,
    required double unitCost,
    String note = '',
    String? createdAt,
  }) async {
    final date = createdAt ?? DateTime.now().toIso8601String().substring(0, 10);
    await transaction(() async {
      final row = await customSelect(
        'SELECT qty_on_hand, cost_price FROM items WHERE id = ?',
        variables: [Variable.withInt(itemId)],
      ).getSingleOrNull();
      if (row == null) return;
      final curQty = row.read<double>('qty_on_hand');
      final curCost = row.read<double>('cost_price');
      final newQty = curQty + qtyDelta;
      final newCost = (docType == 'purchase' && qtyDelta > 0)
          ? computeWeightedAvgCost(
              currentQty: curQty,
              currentCost: curCost,
              addedQty: qtyDelta,
              addedUnitCost: unitCost,
            )
          : curCost;

      await customUpdate(
        'UPDATE items SET qty_on_hand = ?, cost_price = ? WHERE id = ?',
        variables: [
          Variable.withReal(newQty),
          Variable.withReal(newCost),
          Variable.withInt(itemId),
        ],
      );
      await customInsert(
        'INSERT INTO stock_movements (item_id, doc_type, doc_id, qty_delta, unit_cost, total_cost, note, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        variables: [
          Variable.withInt(itemId),
          Variable.withString(docType),
          Variable.withInt(docId),
          Variable.withReal(qtyDelta),
          Variable.withReal(unitCost),
          Variable.withReal(qtyDelta.abs() * unitCost),
          Variable.withString(note),
          Variable.withString(date),
        ],
      );
    });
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

  // ---- Receipts & Entry Attachments ----
  Future<List<Map<String, dynamic>>> loadReceipts({int? entryId}) async {
    final rows = entryId == null
        ? await customSelect(
            'SELECT id, entry_id, file_path, note, created_at FROM receipts ORDER BY id DESC',
          ).get()
        : await customSelect(
            'SELECT id, entry_id, file_path, note, created_at FROM receipts WHERE entry_id = ? ORDER BY id DESC',
            variables: [Variable.withInt(entryId)],
          ).get();
    return rows
        .map((r) => {
              'id': r.read<int>('id'),
              'entry_id': r.readNullable<int>('entry_id'),
              'file_path': r.read<String>('file_path'),
              'note': r.read<String>('note'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> addReceipt(String filePath, String note, {int? entryId}) async {
    return customInsert(
      'INSERT INTO receipts (entry_id, file_path, note, created_at) VALUES (?, ?, ?, ?)',
      variables: [
        entryId == null ? const Variable(null) : Variable.withInt(entryId),
        Variable.withString(filePath),
        Variable.withString(note),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  Future<void> linkReceiptToEntry(int receiptId, int? entryId) async {
    await customUpdate(
      'UPDATE receipts SET entry_id = ? WHERE id = ?',
      variables: [
        entryId == null ? const Variable(null) : Variable.withInt(entryId),
        Variable.withInt(receiptId),
      ],
    );
  }

  Future<String> nextInvoiceNumber() async {
    final row = await customSelect('SELECT COUNT(*) AS c FROM invoices').getSingle();
    final seq = row.read<int>('c') + 1;
    final yr = DateTime.now().year;
    return 'INV-$yr-${seq.toString().padLeft(4, '0')}';
  }

  Future<void> deleteReceipt(int id) async {
    await customUpdate(
      'DELETE FROM receipts WHERE id = ?',
      variables: [Variable.withInt(id)],
    );
  }

  // ---- Fiscal Periods ----
  Future<List<Map<String, dynamic>>> loadFiscalPeriods() async {
    final rows = await customSelect(
      'SELECT id, name, start_date, end_date, is_closed, closed_at, closing_entry_id FROM fiscal_periods ORDER BY start_date DESC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'name': r.read<String>('name'),
              'start_date': r.read<String>('start_date'),
              'end_date': r.read<String>('end_date'),
              'is_closed': r.read<int>('is_closed'),
              'closed_at': r.read<String>('closed_at'),
              'closing_entry_id': r.readNullable<int>('closing_entry_id'),
            })
        .toList();
  }

  Future<int> createFiscalPeriod({
    required String name,
    required String startDate,
    required String endDate,
  }) async {
    return customInsert(
      'INSERT INTO fiscal_periods (name, start_date, end_date, is_closed, closed_at) VALUES (?, ?, ?, 0, ?)',
      variables: [
        Variable.withString(name),
        Variable.withString(startDate),
        Variable.withString(endDate),
        Variable.withString(''),
      ],
    );
  }

  Future<void> markFiscalPeriodClosed(int id, int? closingEntryId) async {
    await customUpdate(
      'UPDATE fiscal_periods SET is_closed = 1, closed_at = ?, closing_entry_id = ? WHERE id = ?',
      variables: [
        Variable.withString(DateTime.now().toIso8601String()),
        closingEntryId == null ? const Variable(null) : Variable.withInt(closingEntryId),
        Variable.withInt(id),
      ],
    );
  }

  // ---- Users & Audit Log ----
  Future<List<Map<String, dynamic>>> loadUsers() async {
    final rows = await customSelect(
      'SELECT id, name, role, is_active, created_at FROM app_users ORDER BY id ASC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'name': r.read<String>('name'),
              'role': r.read<String>('role'),
              'is_active': r.read<int>('is_active'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> addUser({required String name, required String role}) async {
    return customInsert(
      'INSERT INTO app_users (name, role, is_active, created_at) VALUES (?, ?, 1, ?)',
      variables: [
        Variable.withString(name),
        Variable.withString(role),
        Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
      ],
    );
  }

  Future<void> updateUserRole(int id, String role) async {
    await customUpdate(
      'UPDATE app_users SET role = ? WHERE id = ?',
      variables: [Variable.withString(role), Variable.withInt(id)],
    );
  }

  Future<List<Map<String, dynamic>>> loadAuditLogs({int limit = 200}) async {
    final rows = await customSelect(
      'SELECT id, actor_name, actor_role, action, entity_type, entity_id, details, created_at '
      'FROM audit_logs ORDER BY id DESC LIMIT ?',
      variables: [Variable.withInt(limit)],
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'actor_name': r.read<String>('actor_name'),
              'actor_role': r.read<String>('actor_role'),
              'action': r.read<String>('action'),
              'entity_type': r.read<String>('entity_type'),
              'entity_id': r.read<String>('entity_id'),
              'details': r.read<String>('details'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<void> addAuditLog({
    required String actorName,
    required String actorRole,
    required String action,
    required String entityType,
    String entityId = '',
    String details = '',
    String? summary,
  }) async {
    await customInsert(
      'INSERT INTO audit_logs (actor_name, actor_role, action, entity_type, entity_id, details, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(actorName),
        Variable.withString(actorRole),
        Variable.withString(action),
        Variable.withString(entityType),
        Variable.withString(entityId),
        Variable.withString(summary ?? details),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  // ---- Bank Statement Reconciliation ----
  Future<List<Map<String, dynamic>>> loadBankStatementLines() async {
    final rows = await customSelect(
      'SELECT id, stmt_date, description, reference, amount, direction, matched_entry_id, status, created_at '
      'FROM bank_statement_lines ORDER BY stmt_date DESC, id DESC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'stmt_date': r.read<String>('stmt_date'),
              'description': r.read<String>('description'),
              'reference': r.read<String>('reference'),
              'amount': r.read<double>('amount'),
              'direction': r.read<String>('direction'),
              'matched_entry_id': r.readNullable<int>('matched_entry_id'),
              'status': r.read<String>('status'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> addBankStatementLine({
    required String stmtDate,
    required String description,
    String reference = '',
    required double amount,
    required String direction,
  }) async {
    return customInsert(
      'INSERT INTO bank_statement_lines (stmt_date, description, reference, amount, direction, status, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(stmtDate),
        Variable.withString(description),
        Variable.withString(reference),
        Variable.withReal(amount),
        Variable.withString(direction),
        Variable.withString('unmatched'),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  Future<void> matchBankStatementLine(int lineId, int? entryId, String status) async {
    await customUpdate(
      'UPDATE bank_statement_lines SET matched_entry_id = ?, status = ? WHERE id = ?',
      variables: [
        entryId == null ? const Variable(null) : Variable.withInt(entryId),
        Variable.withString(status),
        Variable.withInt(lineId),
      ],
    );
  }

  Future<void> deleteBankStatementLine(int id) async {
    await customUpdate(
      'DELETE FROM bank_statement_lines WHERE id = ?',
      variables: [Variable.withInt(id)],
    );
  }

  // ---- Tax & Zakat Returns ----
  Future<List<Map<String, dynamic>>> loadTaxReturns() async {
    final rows = await customSelect(
      'SELECT id, period_name, from_date, to_date, output_vat, input_vat, zero_rated_sales, exempt_sales, net_vat_due, zakat_base, zakat_due, status, journal_entry_id, created_at '
      'FROM tax_returns ORDER BY id DESC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'period_name': r.read<String>('period_name'),
              'from_date': r.read<String>('from_date'),
              'to_date': r.read<String>('to_date'),
              'output_vat': r.read<double>('output_vat'),
              'input_vat': r.read<double>('input_vat'),
              'zero_rated_sales': r.read<double>('zero_rated_sales'),
              'exempt_sales': r.read<double>('exempt_sales'),
              'net_vat_due': r.read<double>('net_vat_due'),
              'zakat_base': r.read<double>('zakat_base'),
              'zakat_due': r.read<double>('zakat_due'),
              'status': r.read<String>('status'),
              'journal_entry_id': r.readNullable<int>('journal_entry_id'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> saveTaxReturn({
    required String periodName,
    required String fromDate,
    required String toDate,
    required double outputVat,
    required double inputVat,
    required double zeroRatedSales,
    required double exemptSales,
    required double netVatDue,
    required double zakatBase,
    required double zakatDue,
    int? journalEntryId,
  }) async {
    return customInsert(
      'INSERT INTO tax_returns (period_name, from_date, to_date, output_vat, input_vat, zero_rated_sales, exempt_sales, net_vat_due, zakat_base, zakat_due, status, journal_entry_id, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(periodName),
        Variable.withString(fromDate),
        Variable.withString(toDate),
        Variable.withReal(outputVat),
        Variable.withReal(inputVat),
        Variable.withReal(zeroRatedSales),
        Variable.withReal(exemptSales),
        Variable.withReal(netVatDue),
        Variable.withReal(zakatBase),
        Variable.withReal(zakatDue),
        Variable.withString('filed'),
        journalEntryId == null ? const Variable(null) : Variable.withInt(journalEntryId),
        Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
      ],
    );
  }

  // ---- Fixed Assets ----
  Future<List<Map<String, dynamic>>> loadFixedAssets() async {
    final rows = await customSelect(
      'SELECT id, asset_code, name, purchase_date, cost, salvage_value, useful_life_months, method, accumulated_dep, last_dep_date, created_at '
      'FROM fixed_assets ORDER BY id DESC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'asset_code': r.read<String>('asset_code'),
              'name': r.read<String>('name'),
              'purchase_date': r.read<String>('purchase_date'),
              'cost': r.read<double>('cost'),
              'salvage_value': r.read<double>('salvage_value'),
              'useful_life_months': r.read<int>('useful_life_months'),
              'method': r.read<String>('method'),
              'accumulated_dep': r.read<double>('accumulated_dep'),
              'last_dep_date': r.read<String>('last_dep_date'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> addFixedAsset({
    String assetCode = '',
    required String name,
    required String purchaseDate,
    required double cost,
    double salvageValue = 0,
    int usefulLifeMonths = 60,
    String method = 'straight_line',
  }) async {
    return customInsert(
      'INSERT INTO fixed_assets (asset_code, name, purchase_date, cost, salvage_value, useful_life_months, method, accumulated_dep, last_dep_date, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?, ?)',
      variables: [
        Variable.withString(assetCode),
        Variable.withString(name),
        Variable.withString(purchaseDate),
        Variable.withReal(cost),
        Variable.withReal(salvageValue),
        Variable.withInt(usefulLifeMonths),
        Variable.withString(method),
        Variable.withString(''),
        Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
      ],
    );
  }

  Future<void> updateAssetDepreciation(int id, double newAccumulated, String depDate) async {
    await customUpdate(
      'UPDATE fixed_assets SET accumulated_dep = ?, last_dep_date = ? WHERE id = ?',
      variables: [
        Variable.withReal(newAccumulated),
        Variable.withString(depDate),
        Variable.withInt(id),
      ],
    );
  }

  Future<void> deleteFixedAsset(int id) async {
    await customUpdate('DELETE FROM fixed_assets WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  // ---- Budgets ----
  Future<List<Map<String, dynamic>>> loadBudgets() async {
    final rows = await customSelect(
      'SELECT id, account_code, period_name, from_date, to_date, planned_amount, created_at FROM budgets ORDER BY id DESC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'account_code': r.read<String>('account_code'),
              'period_name': r.read<String>('period_name'),
              'from_date': r.read<String>('from_date'),
              'to_date': r.read<String>('to_date'),
              'planned_amount': r.read<double>('planned_amount'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> addBudget({
    required String accountCode,
    required String periodName,
    required String fromDate,
    required String toDate,
    required double plannedAmount,
  }) async {
    return customInsert(
      'INSERT INTO budgets (account_code, period_name, from_date, to_date, planned_amount, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(accountCode),
        Variable.withString(periodName),
        Variable.withString(fromDate),
        Variable.withString(toDate),
        Variable.withReal(plannedAmount),
        Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
      ],
    );
  }

  Future<void> deleteBudget(int id) async {
    await customUpdate('DELETE FROM budgets WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  // ---- Recurring, Accruals & Prepayments ----
  Future<List<Map<String, dynamic>>> loadRecurringEntries() async {
    final rows = await customSelect(
      'SELECT id, title, kind, frequency, next_run_date, lines_json, is_active, last_run_date, created_at '
      'FROM recurring_entries ORDER BY next_run_date ASC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'title': r.read<String>('title'),
              'kind': r.read<String>('kind'),
              'frequency': r.read<String>('frequency'),
              'next_run_date': r.read<String>('next_run_date'),
              'lines_json': r.read<String>('lines_json'),
              'is_active': r.read<int>('is_active'),
              'last_run_date': r.read<String>('last_run_date'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> addRecurringEntry({
    required String title,
    String kind = 'recurring',
    String frequency = 'monthly',
    required String nextRunDate,
    required List<List<dynamic>> lines,
  }) async {
    return customInsert(
      'INSERT INTO recurring_entries (title, kind, frequency, next_run_date, lines_json, is_active, last_run_date, created_at) '
      'VALUES (?, ?, ?, ?, ?, 1, ?, ?)',
      variables: [
        Variable.withString(title),
        Variable.withString(kind),
        Variable.withString(frequency),
        Variable.withString(nextRunDate),
        Variable.withString(jsonEncode(lines)),
        Variable.withString(''),
        Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
      ],
    );
  }

  Future<void> markRecurringRan(int id, String lastRunDate, String nextRunDate) async {
    await customUpdate(
      'UPDATE recurring_entries SET last_run_date = ?, next_run_date = ? WHERE id = ?',
      variables: [
        Variable.withString(lastRunDate),
        Variable.withString(nextRunDate),
        Variable.withInt(id),
      ],
    );
  }

  Future<void> deleteRecurringEntry(int id) async {
    await customUpdate('DELETE FROM recurring_entries WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  // ---- Local Barcode Scan History ----
  Future<List<Map<String, dynamic>>> loadBarcodeScanHistory({
    String companyId = 'default',
    int limit = 50,
  }) async {
    final rows = await customSelect(
      'SELECT id, barcode, item_id, item_name, source, company_id, scanned_at '
      'FROM barcode_scan_history WHERE company_id = ? ORDER BY id DESC LIMIT ?',
      variables: [
        Variable.withString(companyId),
        Variable.withInt(limit.clamp(1, 200).toInt()),
      ],
    ).get();
    return rows
        .map((row) => <String, dynamic>{
              'id': row.read<int>('id'),
              'barcode': row.read<String>('barcode'),
              'item_id': row.readNullable<int>('item_id'),
              'item_name': row.read<String>('item_name'),
              'source': row.read<String>('source'),
              'company_id': row.read<String>('company_id'),
              'scanned_at': row.read<String>('scanned_at'),
            })
        .toList();
  }

  Future<int> addBarcodeScanHistory({
    required String barcode,
    int? itemId,
    String itemName = '',
    String source = 'camera',
    String companyId = 'default',
  }) async {
    final value = barcode.trim();
    if (value.isEmpty) return 0;
    return customInsert(
      'INSERT INTO barcode_scan_history '
      '(barcode, item_id, item_name, source, company_id, scanned_at) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(value),
        itemId == null ? const Variable(null) : Variable.withInt(itemId),
        Variable.withString(itemName.trim()),
        Variable.withString(source),
        Variable.withString(companyId),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  Future<void> clearBarcodeScanHistory({String companyId = 'default'}) async {
    await customUpdate(
      'DELETE FROM barcode_scan_history WHERE company_id = ?',
      variables: [Variable.withString(companyId)],
    );
  }

  // ---- Employees & Payroll ----
  Future<List<Map<String, dynamic>>> loadEmployees() async {
    final rows = await customSelect(
      'SELECT id, name, role, base_salary, allowances, advance_balance, default_deduction, is_active, created_at '
      'FROM employees ORDER BY name COLLATE NOCASE ASC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'name': r.read<String>('name'),
              'role': r.read<String>('role'),
              'base_salary': r.read<double>('base_salary'),
              'allowances': r.read<double>('allowances'),
              'advance_balance': r.read<double>('advance_balance'),
              'default_deduction': r.read<double>('default_deduction'),
              'is_active': r.read<int>('is_active'),
              'created_at': r.read<String>('created_at'),
            })
        .toList();
  }

  Future<int> upsertEmployee({
    int? id,
    required String name,
    String role = '',
    required double baseSalary,
    double allowances = 0,
    double advanceBalance = 0,
    double defaultDeduction = 0,
  }) async {
    if (id != null && id > 0) {
      await customUpdate(
        'UPDATE employees SET name=?, role=?, base_salary=?, allowances=?, advance_balance=?, default_deduction=? WHERE id=?',
        variables: [
          Variable.withString(name),
          Variable.withString(role),
          Variable.withReal(baseSalary),
          Variable.withReal(allowances),
          Variable.withReal(advanceBalance),
          Variable.withReal(defaultDeduction),
          Variable.withInt(id),
        ],
      );
      return id;
    }
    return customInsert(
      'INSERT INTO employees (name, role, base_salary, allowances, advance_balance, default_deduction, is_active, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, 1, ?)',
      variables: [
        Variable.withString(name),
        Variable.withString(role),
        Variable.withReal(baseSalary),
        Variable.withReal(allowances),
        Variable.withReal(advanceBalance),
        Variable.withReal(defaultDeduction),
        Variable.withString(DateTime.now().toIso8601String().substring(0, 10)),
      ],
    );
  }

  Future<void> updateEmployeeAdvance(int id, double newAdvance) async {
    await customUpdate(
      'UPDATE employees SET advance_balance = ? WHERE id = ?',
      variables: [Variable.withReal(newAdvance), Variable.withInt(id)],
    );
  }

  Future<void> deleteEmployee(int id) async {
    await customUpdate('DELETE FROM employees WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  Future<List<Map<String, dynamic>>> loadPayrollRuns() async {
    final rows = await customSelect(
      'SELECT id, period_name, run_date, gross_pay, advances_deducted, other_deductions, net_pay, pay_account, journal_entry_id '
      'FROM payroll_runs ORDER BY id DESC',
    ).get();
    return rows
        .map((r) => <String, dynamic>{
              'id': r.read<int>('id'),
              'period_name': r.read<String>('period_name'),
              'run_date': r.read<String>('run_date'),
              'gross_pay': r.read<double>('gross_pay'),
              'advances_deducted': r.read<double>('advances_deducted'),
              'other_deductions': r.read<double>('other_deductions'),
              'net_pay': r.read<double>('net_pay'),
              'pay_account': r.read<String>('pay_account'),
              'journal_entry_id': r.readNullable<int>('journal_entry_id'),
            })
        .toList();
  }

  Future<int> savePayrollRun({
    required String periodName,
    required String runDate,
    required double grossPay,
    required double advancesDeducted,
    required double otherDeductions,
    required double netPay,
    String payAccount = '1020',
    int? journalEntryId,
  }) async {
    return customInsert(
      'INSERT INTO payroll_runs (period_name, run_date, gross_pay, advances_deducted, other_deductions, net_pay, pay_account, journal_entry_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(periodName),
        Variable.withString(runDate),
        Variable.withReal(grossPay),
        Variable.withReal(advancesDeducted),
        Variable.withReal(otherDeductions),
        Variable.withReal(netPay),
        Variable.withString(payAccount),
        journalEntryId == null ? const Variable(null) : Variable.withInt(journalEntryId),
      ],
    );
  }

  /// Creates the Phase 2 AI tables (idempotent). Shared by onCreate and the
  /// v7 -> v8 upgrade so the two schemas cannot drift apart.
  Future<void> _createAiTables() async {
    await customStatement('''
    CREATE TABLE IF NOT EXISTS ai_feedback_examples (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      task_type TEXT NOT NULL,
      feature_schema_version INTEGER NOT NULL,
      normalizer_version INTEGER NOT NULL,
      features_blob BLOB NOT NULL,
      input_fingerprint TEXT NOT NULL,
      suggested_account_code TEXT,
      target_account_code TEXT,
      feedback_kind TEXT NOT NULL,
      source_entry_id INTEGER,
      created_at TEXT NOT NULL
    );
    ''');
    await customStatement('''
    CREATE TABLE IF NOT EXISTS ai_models (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      task_type TEXT NOT NULL,
      model_version TEXT NOT NULL,
      feature_schema_version INTEGER NOT NULL,
      artifact_blob BLOB NOT NULL,
      sha256 TEXT NOT NULL,
      training_count INTEGER NOT NULL,
      validation_count INTEGER NOT NULL,
      macro_f1 REAL NOT NULL,
      baseline_macro_f1 REAL NOT NULL,
      status TEXT NOT NULL,
      created_at TEXT NOT NULL,
      activated_at TEXT
    );
    ''');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_fb_fingerprint ON ai_feedback_examples (task_type, feature_schema_version, input_fingerprint)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_ai_fb_task ON ai_feedback_examples (task_type)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_ai_fb_target ON ai_feedback_examples (target_account_code)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_ai_fb_created ON ai_feedback_examples (created_at)');
  }

  // ---- Data Reset ----
  Future<void> freshBooks() async {
    // AI training data and models are tied to the chart of accounts that is
    // being replaced; keeping them would let a model learn from deleted books.
    await customUpdate('DELETE FROM ai_feedback_examples');
    await customUpdate('DELETE FROM ai_models');
    await customUpdate('DELETE FROM journal_lines');
    await customUpdate('DELETE FROM journal_entries');
    await customUpdate('DELETE FROM accounts');
    await _seedDefaultAccounts();
  }

  Future<void> eraseAllData() async {
    await customUpdate('DELETE FROM ai_feedback_examples');
    await customUpdate('DELETE FROM ai_models');
    await customUpdate('DELETE FROM journal_lines');
    await customUpdate('DELETE FROM journal_entries');
    await customUpdate('DELETE FROM accounts');
    await customUpdate('DELETE FROM parties');
    await customUpdate('DELETE FROM debts');
    await customUpdate('DELETE FROM vouchers');
    await customUpdate('DELETE FROM stock_movements');
    await customUpdate('DELETE FROM items');
    await customUpdate('DELETE FROM invoices');
    await customUpdate('DELETE FROM bank_notices');
    await customUpdate('DELETE FROM tape_items');
    await customUpdate('DELETE FROM calc_history');
    await customUpdate('DELETE FROM receipts');
    await customUpdate('DELETE FROM fiscal_periods');
    await customUpdate('DELETE FROM audit_logs');
    await customUpdate('DELETE FROM bank_statement_lines');
    await customUpdate('DELETE FROM tax_returns');
    await customUpdate('DELETE FROM fixed_assets');
    await customUpdate('DELETE FROM budgets');
    await customUpdate('DELETE FROM recurring_entries');
    await customUpdate('DELETE FROM payroll_runs');
    await customUpdate('DELETE FROM employees');
    await customUpdate('DELETE FROM barcode_scan_history');
    await customUpdate('DELETE FROM app_users');
    await customUpdate('DELETE FROM app_settings');
    await _seedDefaultAccounts();
    await _seedDefaultOwner();
  }
}
