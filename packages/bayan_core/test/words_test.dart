import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final cases = (loadGolden('words.json') as List).cast<Map<String, dynamic>>();

  group('numToWordsAr & numToWordsEn (golden)', () {
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final n = c['n'] as num;
      final cur = c['cur'] as String;
      final arExpected = (c['ar'] as Map<String, dynamic>)['out'] as String;
      final enExpected = (c['en'] as Map<String, dynamic>)['out'] as String;

      test('case $i: $n $cur', () {
        expect(numToWordsAr(n, curCode: cur), equals(arExpected));
        expect(numToWordsEn(n, curCode: cur), equals(enExpected));
      });
    }
  });
}
