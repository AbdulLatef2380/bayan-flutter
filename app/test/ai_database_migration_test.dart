import 'package:bayan_pro/data/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('v7 -> v8 adds AI tables and keeps existing data', () async {
    final db = AppDatabase(NativeDatabase.memory(setup: (raw) {
      // Minimal v7-shaped database: drift sees user_version 7 and upgrades.
      raw.execute('PRAGMA user_version = 7');
      raw.execute('CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      raw.execute("INSERT INTO app_settings (key, value) VALUES ('ai_sector', 'retail')");
      raw.execute('CREATE TABLE accounts (code TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL)');
      raw.execute("INSERT INTO accounts (code, name, type) VALUES ('5100', 'Rent', 'X')");
    }));
    addTearDown(db.close);

    expect(await db.getSetting('ai_sector'), 'retail');
    final acc = await db.customSelect('SELECT COUNT(*) AS c FROM accounts').getSingle();
    expect(acc.read<int>('c'), 1);

    final tables = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    final names = tables.map((r) => r.read<String>('name')).toSet();
    expect(names, containsAll(['ai_feedback_examples', 'ai_models']));

    final cols = (await db.customSelect('PRAGMA table_info(ai_feedback_examples)').get())
        .map((r) => r.read<String>('name'))
        .toSet();
    expect(cols.contains('features_blob'), isTrue);
    // Raw description text must not have a column (spec 7.3).
    expect(cols.any((c) => c.contains('desc') || c == 'text'), isFalse);

    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 8);
  });

  test('fresh install also creates the AI tables', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final r = await db.customSelect('SELECT COUNT(*) AS c FROM ai_feedback_examples').getSingle();
    expect(r.read<int>('c'), 0);
    final m = await db.customSelect('SELECT COUNT(*) AS c FROM ai_models').getSingle();
    expect(m.read<int>('c'), 0);
  });
}
