import 'dart:convert';
import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/data/bayan_pro_importer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BayanProImporter imports legacy bayan_pro.json into Drift SQLite', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final sampleLegacy = jsonEncode({
      'ui_v': 2,
      'theme': 'carbon',
      'ui_lang': 'ar',
      'cur': 'SDG',
      'prec': 10,
      'fy': 4,
      'tape': [
        {'op': '=', 'val': '100', 'rate': 15.0},
        {'op': '+', 'val': '50', 'rate': 15.0},
      ],
      'history': [
        ['2+3', '5'],
      ],
      'books': {
        'accounts': [
          {'code': '1010', 'name': 'Cash', 'type': 'A'},
          {'code': '3010', 'name': "Owner's capital", 'type': 'E'},
        ],
        'entries': [
          {
            'id': 1,
            'date': '2026-01-01',
            'desc': 'Opening',
            'lines': [
              ['1010', 50000.0, 0.0],
              ['3010', 0.0, 50000.0],
            ],
          }
        ],
        'seq': 2,
        'debts': [
          {'party': 'Ali', 'kind': 'receivable', 'amount': 1200.0, 'date': '2026-01-05'},
        ],
        'invoices': [],
        'bank_notices': [],
      },
    });

    final summary = await BayanProImporter.importJsonString(db, sampleLegacy);
    expect(summary.accounts, 2);
    expect(summary.entries, 1);
    expect(summary.debts, 1);
    expect(summary.tapeItems, 2);
    expect(summary.historyItems, 1);

    final settings = await db.loadAllSettings();
    expect(settings['cur'], 'SDG');
    expect(settings['fy'], '4');

    final books = await db.loadAccountingBooks();
    expect(books.entries.length, 1);
    expect(books.seq, 2);
    expect(books.ledger('*').last[1], ['Balanced']);

    final exported = await BayanProImporter.exportJsonMap(db);
    expect(exported['cur'], 'SDG');
    expect((exported['books'] as Map)['entries'], hasLength(1));
  });
}
