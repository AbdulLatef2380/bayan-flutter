import 'dart:typed_data';

import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/services/ai_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Future<int> _add(AiRepository r, String fp, String target) => r.upsertFeedback(
      taskType: 'expense_account',
      featureSchemaVersion: 1,
      normalizerVersion: 2,
      featuresBlob: Uint8List.fromList([1, 0, 0]),
      fingerprint: fp,
      feedbackKind: AiFeedbackKind.accepted,
      suggestedAccountCode: target,
      targetAccountCode: target,
    );

void main() {
  test('examples live only in their own company database', () async {
    final a = AppDatabase.inMemory();
    final b = AppDatabase.inMemory();
    addTearDown(a.close);
    addTearDown(b.close);
    final ra = AiRepository(a);
    final rb = AiRepository(b);

    await _add(ra, 'aaaa', '5100');
    await _add(ra, 'bbbb', '5120');

    expect((await ra.stats()).total, 2);
    expect((await rb.stats()).total, 0);

    await rb.clearAll();
    expect((await ra.stats()).total, 2);
  });

  test('freshBooks and eraseAllData remove AI data of that company', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final r = AiRepository(db);

    await _add(r, 'aaaa', '5100');
    await db.freshBooks();
    expect((await r.stats()).total, 0);

    await _add(r, 'cccc', '5100');
    await db.eraseAllData();
    expect((await r.stats()).total, 0);
  });
}
