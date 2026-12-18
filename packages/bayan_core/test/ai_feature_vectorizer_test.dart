import 'dart:typed_data';

import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';

void main() {
  group('AiFeatureVectorizer', () {
    test('is deterministic', () {
      final a = AiFeatureVectorizer.vectorize('دفع فاتورة الكهرباء', taskType: 'expense_account');
      final b = AiFeatureVectorizer.vectorize('دفع فاتورة الكهرباء', taskType: 'expense_account');
      expect(a.fingerprint, b.fingerprint);
      expect(a.counts, b.counts);
    });

    test('digit variants and diacritics give the same fingerprint', () {
      final a = AiFeatureVectorizer.vectorize('فاتورة كهرباء ١٢٣٤', taskType: 'expense_account');
      final b = AiFeatureVectorizer.vectorize('فَاتُورَة كهرباء 99', taskType: 'expense_account');
      expect(a.fingerprint, b.fingerprint);
    });

    test('numbers never become features', () {
      final v = AiFeatureVectorizer.vectorize('1042 2026', taskType: 'expense_account');
      expect(v.isEmpty, isTrue);
    });

    test('task type changes the fingerprint', () {
      final a = AiFeatureVectorizer.vectorize('rent office', taskType: 'expense_account');
      final b = AiFeatureVectorizer.vectorize('rent office', taskType: 'asset_account');
      expect(a.fingerprint, isNot(b.fingerprint));
    });

    test('bytes round-trip and reject corruption', () {
      final v = AiFeatureVectorizer.vectorize('office rent december', taskType: 'expense_account');
      final bytes = v.toBytes();
      expect(
        AiFeatureVector.countsFromBytes(bytes, expectedSchema: AiFeatureVectorizer.schemaVersion),
        v.counts,
      );
      expect(AiFeatureVector.countsFromBytes(bytes, expectedSchema: 99), isNull);
      expect(
        AiFeatureVector.countsFromBytes(Uint8List.sublistView(bytes, 0, bytes.length - 1),
            expectedSchema: AiFeatureVectorizer.schemaVersion),
        isNull,
      );
    });
  });
}
