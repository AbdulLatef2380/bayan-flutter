import 'dart:convert';
import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'app_database.dart';

class ImportSummary {
  final int accounts;
  final int entries;
  final int debts;
  final int invoices;
  final int bankNotices;
  final int tapeItems;
  final int historyItems;

  const ImportSummary({
    required this.accounts,
    required this.entries,
    required this.debts,
    required this.invoices,
    required this.bankNotices,
    required this.tapeItems,
    required this.historyItems,
  });
}

class BayanProImporter {
  /// Imports a legacy `bayan_pro.json` backup/store file into Drift SQLite.
  static Future<ImportSummary> importJsonString(
    AppDatabase db,
    String jsonStr,
  ) async {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid bayan_pro.json root object');
    }

    var accCount = 0;
    var entryCount = 0;
    var debtCount = 0;
    var invCount = 0;
    var bnCount = 0;
    var tapeCount = 0;
    var histCount = 0;

    await db.transaction(() async {
      // 1. Settings
      const scalarKeys = [
        'theme',
        'mode',
        'angle',
        'ui_lang',
        'prec',
        'cur',
        'tax_rate',
        'fy',
        'datefmt',
        'adigits',
        'memory',
      ];
      for (final k in scalarKeys) {
        if (decoded.containsKey(k) && decoded[k] != null) {
          await db.setSetting(k, decoded[k].toString());
        }
      }
      if (decoded['company'] is Map) {
        await db.setSetting('company', jsonEncode(decoded['company']));
      }

      // 2. Books
      final bk = decoded['books'];
      if (bk is Map<String, dynamic>) {
        final accs = bk['accounts'];
        if (accs is List) {
          await db.customUpdate('DELETE FROM accounts');
          for (final a in accs) {
            if (a is Map) {
              await db.customInsert(
                'INSERT OR REPLACE INTO accounts (code, name, type) VALUES (?, ?, ?)',
                variables: [
                  Variable.withString((a['code'] ?? '').toString()),
                  Variable.withString((a['name'] ?? '').toString()),
                  Variable.withString((a['type'] ?? 'A').toString()),
                ],
              );
              accCount++;
            }
          }
        }

        final entries = bk['entries'];
        if (entries is List) {
          await db.customUpdate('DELETE FROM journal_lines');
          await db.customUpdate('DELETE FROM journal_entries');
          var maxId = 0;
          for (final e in entries) {
            if (e is Map) {
              final rawId = (e['id'] as num?)?.toInt() ?? 0;
              final id = rawId > 0 ? rawId : (++maxId);
              if (id > maxId) maxId = id;
              await db.customInsert(
                'INSERT INTO journal_entries (id, entry_date, description, currency, fx_rate, is_reversal) VALUES (?, ?, ?, ?, ?, ?)',
                variables: [
                  Variable.withInt(id),
                  Variable.withString((e['date'] ?? '').toString()),
                  Variable.withString((e['desc'] ?? '').toString()),
                  Variable.withString((e['currency'] ?? '').toString()),
                  Variable.withReal(((e['fx_rate'] as num?) ?? 1.0).toDouble()),
                  Variable.withInt((e['is_reversal'] == true || e['is_reversal'] == 1) ? 1 : 0),
                ],
              );
              final lines = e['lines'];
              if (lines is List) {
                for (final l in lines) {
                  if (l is List && l.length >= 3) {
                    final dr = Decimal.parse((l[1] ?? 0).toString());
                    final cr = Decimal.parse((l[2] ?? 0).toString());
                    final cc = l.length > 3 ? (l[3] ?? '').toString() : '';
                    final cur = l.length > 4 ? (l[4] ?? '').toString() : '';
                    final fx = l.length > 5 && l[5] is num ? (l[5] as num).toDouble() : 1.0;
                    final fAmt = l.length > 6 && l[6] is num ? (l[6] as num).toDouble() : 0.0;
                    await db.customInsert(
                      'INSERT INTO journal_lines (entry_id, account_code, debit, credit, cost_center, currency, fx_rate, foreign_amount) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
                      variables: [
                        Variable.withInt(id),
                        Variable.withString(l[0].toString()),
                        Variable.withString(dr.toString()),
                        Variable.withString(cr.toString()),
                        Variable.withString(cc),
                        Variable.withString(cur),
                        Variable.withReal(fx),
                        Variable.withReal(fAmt),
                      ],
                    );
                  }
                }
              }
              entryCount++;
            }
          }
          final rawSeq = (bk['seq'] as num?)?.toInt() ?? (maxId + 1);
          final seq = rawSeq < 1 ? (maxId + 1) : rawSeq;
          await db.setSetting('books_seq', seq.toString());
        }

        final debts = bk['debts'];
        if (debts is List) {
          await db.customUpdate('DELETE FROM debts');
          for (final d in debts) {
            if (d is Map) {
              await db.addDebt(
                party: (d['party'] ?? '?').toString(),
                kind: (d['kind'] ?? 'receivable').toString(),
                amount: ((d['amount'] as num?) ?? 0.0).toDouble(),
                note: (d['note'] ?? '').toString(),
                createdAt: (d['date'] ?? d['created_at'])?.toString(),
              );
              debtCount++;
            }
          }
        }

        final invoices = bk['invoices'];
        if (invoices is List) {
          await db.customUpdate('DELETE FROM invoices');
          for (final inv in invoices) {
            if (inv is Map) {
              final items = (inv['items'] as List? ?? [])
                  .whereType<List>()
                  .map((x) => x.toList())
                  .toList();
              await db.addInvoice(
                customer: (inv['customer'] ?? '').toString(),
                items: items,
                discVal: ((inv['disc_val'] as num?) ?? 0.0).toDouble(),
                discMode: (inv['disc_mode'] ?? '%').toString(),
                taxRate: ((inv['tax_rate'] as num?) ?? 15.0).toDouble(),
                total: ((inv['total'] as num?) ?? 0.0).toDouble(),
                createdAt: (inv['date'] ?? inv['created_at'])?.toString(),
              );
              invCount++;
            }
          }
        }

        final notices = bk['bank_notices'];
        if (notices is List) {
          await db.customUpdate('DELETE FROM bank_notices');
          for (final n in notices) {
            if (n is Map) {
              await db.addBankNotice(Map<String, dynamic>.from(n));
              bnCount++;
            }
          }
        }

        final parties = bk['parties'];
        if (parties is List) {
          await db.customUpdate('DELETE FROM parties');
          for (final p in parties) {
            if (p is Map) {
              await db.customInsert(
                'INSERT OR REPLACE INTO parties (id, name, kind, phone, email, tax_id, address, account_code, opening_balance, notes, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                variables: [
                  Variable.withInt(((p['id'] as num?) ?? 0).toInt()),
                  Variable.withString((p['name'] ?? '').toString()),
                  Variable.withString((p['kind'] ?? 'customer').toString()),
                  Variable.withString((p['phone'] ?? '').toString()),
                  Variable.withString((p['email'] ?? '').toString()),
                  Variable.withString((p['tax_id'] ?? '').toString()),
                  Variable.withString((p['address'] ?? '').toString()),
                  Variable.withString((p['account_code'] ?? '1100').toString()),
                  Variable.withReal(((p['opening_balance'] as num?) ?? 0.0).toDouble()),
                  Variable.withString((p['notes'] ?? '').toString()),
                  Variable.withString((p['created_at'] ?? DateTime.now().toIso8601String()).toString()),
                ],
              );
            }
          }
        }

        final items = bk['items'];
        if (items is List) {
          await db.customUpdate('DELETE FROM items');
          for (final it in items) {
            if (it is Map) {
              await db.customInsert(
                'INSERT OR REPLACE INTO items (id, sku, name, unit, cost_price, sale_price, qty_on_hand, min_stock, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                variables: [
                  Variable.withInt(((it['id'] as num?) ?? 0).toInt()),
                  Variable.withString((it['sku'] ?? '').toString()),
                  Variable.withString((it['name'] ?? '').toString()),
                  Variable.withString((it['unit'] ?? 'pcs').toString()),
                  Variable.withReal(((it['cost_price'] as num?) ?? 0.0).toDouble()),
                  Variable.withReal(((it['sale_price'] as num?) ?? 0.0).toDouble()),
                  Variable.withReal(((it['qty_on_hand'] as num?) ?? 0.0).toDouble()),
                  Variable.withReal(((it['min_stock'] as num?) ?? 0.0).toDouble()),
                  Variable.withString((it['created_at'] ?? DateTime.now().toIso8601String()).toString()),
                ],
              );
            }
          }
        }

        final vouchers = bk['vouchers'];
        if (vouchers is List) {
          await db.customUpdate('DELETE FROM vouchers');
          for (final v in vouchers) {
            if (v is Map) {
              await db.customInsert(
                'INSERT OR REPLACE INTO vouchers (id, kind, party_id, party_name, amount, pay_account, note, journal_entry_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                variables: [
                  Variable.withInt(((v['id'] as num?) ?? 0).toInt()),
                  Variable.withString((v['kind'] ?? 'receipt').toString()),
                  v['party_id'] == null ? const Variable(null) : Variable.withInt((v['party_id'] as num).toInt()),
                  Variable.withString((v['party_name'] ?? '').toString()),
                  Variable.withReal(((v['amount'] as num?) ?? 0.0).toDouble()),
                  Variable.withString((v['pay_account'] ?? '1010').toString()),
                  Variable.withString((v['note'] ?? '').toString()),
                  v['journal_entry_id'] == null ? const Variable(null) : Variable.withInt((v['journal_entry_id'] as num).toInt()),
                  Variable.withString((v['created_at'] ?? DateTime.now().toIso8601String()).toString()),
                ],
              );
            }
          }
        }
      }

      // 3. Tape
      final tape = decoded['tape'];
      if (tape is List) {
        final tapeList = tape
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        await db.replaceTapeItems(tapeList);
        tapeCount = tapeList.length;
      }

      // 4. History
      final hist = decoded['history'];
      if (hist is List) {
        await db.clearHistory();
        for (final h in hist) {
          if (h is List && h.length >= 2) {
            await db.addHistory(h[0].toString(), h[1].toString());
            histCount++;
          }
        }
      }
    });

    return ImportSummary(
      accounts: accCount,
      entries: entryCount,
      debts: debtCount,
      invoices: invCount,
      bankNotices: bnCount,
      tapeItems: tapeCount,
      historyItems: histCount,
    );
  }

  /// Exports the Drift database back into the `bayan_pro.json` format.
  static Future<String> exportJson(AppDatabase db) async => jsonEncode(await exportJsonMap(db));

  static Future<Map<String, dynamic>> exportJsonMap(AppDatabase db) async {
    final settings = await db.loadAllSettings();
    final books = await db.loadAccountingBooks();
    final parties = await db.loadParties();
    final debts = await db.loadDebts();
    final invoices = await db.loadInvoices();
    final vouchers = await db.loadVouchers();
    final items = await db.loadItems();
    final notices = await db.loadBankNotices();
    final tape = await db.loadTapeItems();
    final hist = await db.loadHistory();

    return {
      'ui_v': 2,
      'theme': settings['theme'] ?? 'carbon',
      'mode': settings['mode'] ?? 'scientific',
      'angle': settings['angle'] ?? 'DEG',
      'ui_lang': settings['ui_lang'] ?? 'ar',
      'prec': int.tryParse(settings['prec'] ?? '12') ?? 12,
      'cur': settings['cur'] ?? 'SAR',
      'tax_rate': double.tryParse(settings['tax_rate'] ?? '15.0') ?? 15.0,
      'fy': int.tryParse(settings['fy'] ?? '1') ?? 1,
      if ((settings['company'] ?? '').isNotEmpty) 'company': jsonDecode(settings['company']!),
      'tape': tape,
      'history': hist.map((h) => [h.$1, h.$2]).toList(),
      'books': {
        'accounts': books.accounts.map((a) => a.toJson()).toList(),
        'entries': books.entries.map((e) => e.toJson()).toList(),
        'seq': books.seq,
        'parties': parties,
        'debts': debts,
        'invoices': invoices,
        'vouchers': vouchers,
        'items': items,
        'bank_notices': notices,
      },
    };
  }
}
