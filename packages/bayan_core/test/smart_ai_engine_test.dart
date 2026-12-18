import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

void main() {
  group('BayanSmartAiEngine', () {
    test(
        'suggestAccountForDescription matches Arabic and English keywords and learns from history',
        () {
      final books = AccountingBooks.withDefaults();
      final rentAr = BayanSmartAiEngine.suggestAccountForDescription(
        'دفع إيجار المحل لشهر ديسمبر',
        books.accounts,
      );
      expect(rentAr, isNotNull);
      expect(rentAr!.code, '5100');
      expect(rentAr.confidence, greaterThan(0.8));

      final salaryEn = BayanSmartAiEngine.suggestAccountForDescription(
        'Monthly staff salary payment',
        books.accounts,
      );
      expect(salaryEn, isNotNull);
      expect(salaryEn!.code, '5110');

      // Train on custom historical entry ("حملة إعلانات فيسبوك" -> 5150)
      books.postEntry(
        date: '2026-12-01',
        desc: 'حملة إعلانات فيسبوك',
        lines: [
          JournalLine(
              code: '5150', debit: Decimal.fromInt(800), credit: Decimal.zero),
          JournalLine(
              code: '1020', debit: Decimal.zero, credit: Decimal.fromInt(800)),
        ],
      );
      final learned = BayanSmartAiEngine.suggestAccountForDescription(
        'إعلانات فيسبوك شهرية',
        books.accounts,
        books: books,
      );
      expect(learned, isNotNull);
      expect(learned!.code, '5150');
      expect(learned.learnedFromHistory, isTrue);
    });

    test(
        'parseNaturalLanguageEntry builds complete balanced double-entry from Arabic-Indic & English text',
        () {
      final books = AccountingBooks.withDefaults();
      final draft = BayanSmartAiEngine.parseNaturalLanguageEntry(
        'دفع إيجار المحل ١٥٠٠٠ عبر بنكك',
        books.accounts,
        books: books,
        todayDate: '2026-12-12',
      );
      expect(draft, isNotNull);
      expect(draft!.amount, 15000.0);
      expect(draft.debitCode, '5100');
      expect(draft.creditCode, '1020');
      expect(draft.date, '2026-12-12');

      final saleDraft = BayanSmartAiEngine.parseNaturalLanguageEntry(
        'Cash sales 4250',
        books.accounts,
        books: books,
      );
      expect(saleDraft, isNotNull);
      expect(saleDraft!.amount, 4250.0);
      expect(saleDraft.debitCode, '1010');
      expect(saleDraft.creditCode, '4010');
    });

    test(
        'analyzeFinancialHealth detects duplicates, Z-score outliers, top expenses, and a forecast only from 6 completed months',
        () {
      final books = AccountingBooks.withDefaults();
      books.postEntry(
        date: '2026-12-01',
        desc: 'Sale 1',
        lines: [
          JournalLine(
              code: '1010', debit: Decimal.fromInt(5000), credit: Decimal.zero),
          JournalLine(
              code: '4010', debit: Decimal.zero, credit: Decimal.fromInt(5000)),
        ],
      );
      // Duplicate date + amount
      books.postEntry(
        date: '2026-12-05',
        desc: 'Utility bill A',
        lines: [
          JournalLine(
              code: '5150', debit: Decimal.fromInt(400), credit: Decimal.zero),
          JournalLine(
              code: '1010', debit: Decimal.zero, credit: Decimal.fromInt(400)),
        ],
      );
      books.postEntry(
        date: '2026-12-05',
        desc: 'Utility bill B',
        lines: [
          JournalLine(
              code: '5150', debit: Decimal.fromInt(400), credit: Decimal.zero),
          JournalLine(
              code: '1010', debit: Decimal.zero, credit: Decimal.fromInt(400)),
        ],
      );
      // Statistical outlier needs >= 8 comparable entries (spec 8.2): same
      // account, same direction, same currency.
      for (var i = 0; i < 8; i++) {
        books.postEntry(
          date: '2026-12-${(6 + i).toString().padLeft(2, '0')}',
          desc: 'Normal expense $i',
          lines: [
            JournalLine(
                code: '5150',
                debit: Decimal.fromInt(100),
                credit: Decimal.zero),
            JournalLine(
                code: '1010',
                debit: Decimal.zero,
                credit: Decimal.fromInt(100)),
          ],
        );
      }
      books.postEntry(
        date: '2026-12-11',
        desc: 'Massive equipment purchase',
        lines: [
          JournalLine(
              code: '5150',
              debit: Decimal.fromInt(25000),
              credit: Decimal.zero),
          JournalLine(
              code: '1010',
              debit: Decimal.zero,
              credit: Decimal.fromInt(25000)),
        ],
      );

      final items = const [
        InventoryItem(
          id: 1,
          sku: 'SKU-1',
          name: 'Product A',
          qtyOnHand: 2,
          minStock: 5,
          costPrice: 100,
          sellPrice: 150,
        ),
      ];

      final report = BayanSmartAiEngine.analyzeFinancialHealth(
        books: books,
        items: items,
      );

      expect(report.score, inInclusiveRange(10, 100));
      expect(report.forecast, isEmpty); // 1 month only -> no forecast
      // A second month is still far below the 6-month minimum (spec 8.4).
      books.postEntry(
        date: '2026-11-15',
        desc: 'Prior month sale',
        lines: [
          JournalLine(
              code: '1010', debit: Decimal.fromInt(3000), credit: Decimal.zero),
          JournalLine(
              code: '4010', debit: Decimal.zero, credit: Decimal.fromInt(3000)),
        ],
      );
      final report2 = BayanSmartAiEngine.analyzeFinancialHealth(
          books: books, items: items, asOf: DateTime(2027, 1, 15));
      expect(report2.forecast, isEmpty);
      expect(report2.forecastAssessment!.status,
          ForecastStatus.insufficientData);
      expect(report2.forecastAssessment!.monthsUsed, 2);
      expect(report.topExpenses, isNotEmpty);
      expect(
          report.insights.any((i) => i.titleEn.contains('Duplicate')), isTrue);
      expect(report.insights.any((i) => i.titleEn.contains('Outlier')), isTrue);
      expect(
          report.insights.any((i) => i.titleEn.contains('Low-Stock')), isTrue);

      final sim = BayanSmartAiEngine.simulateScenario(
        baseline: report,
        revenueDeltaPct: 30,
        expenseDeltaPct: -20,
        collectReceivablesAmount: 5000,
      );
      expect(sim.projectedRevenue, greaterThan(report.revenueTotal));
      expect(sim.projectedExpenses, lessThan(report.expenseTotal));
      expect(sim.projectedCash, greaterThan(report.cashTotal));
    });

    test('answerQuery responds accurately in Arabic and English', () {
      final books = AccountingBooks.withDefaults();
      books.postEntry(
        date: '2026-12-10',
        desc: 'Cash sale',
        lines: [
          JournalLine(
              code: '1010', debit: Decimal.fromInt(2000), credit: Decimal.zero),
          JournalLine(
              code: '4010', debit: Decimal.zero, credit: Decimal.fromInt(2000)),
        ],
      );

      final arCash = BayanSmartAiEngine.answerQuery(
        query: 'كم السيولة الحالية؟',
        isAr: true,
        books: books,
        currency: 'SDG',
      );
      expect(arCash, contains('2000.00 SDG'));

      final enProfit = BayanSmartAiEngine.answerQuery(
        query: 'What is our net profit?',
        isAr: false,
        books: books,
        currency: 'SDG',
      );
      expect(enProfit, contains('2000.00 SDG'));
    });

    test(
        'AiUserProfile supports toggle off, custom rules, and custom instructions',
        () {
      final books = AccountingBooks.withDefaults();
      const disabledProfile = AiUserProfile(enabled: false);
      expect(
        BayanSmartAiEngine.suggestAccountForDescription(
            'دفع إيجار', books.accounts,
            profile: disabledProfile),
        isNull,
      );
      expect(
        BayanSmartAiEngine.answerQuery(
          query: 'كم السيولة؟',
          isAr: true,
          books: books,
          currency: 'SDG',
          profile: disabledProfile,
        ),
        contains('متوقفة'),
      );

      const customProfile = AiUserProfile(
        enabled: true,
        sector: 'retail',
        customInstructions: 'استخدم بنكك كحساب افتراضي',
        customMappingsText: 'تغليف=5150',
      );
      final customMatch = BayanSmartAiEngine.suggestAccountForDescription(
        'مصاريف تغليف الطلبات',
        books.accounts,
        profile: customProfile,
      );
      expect(customMatch, isNotNull);
      expect(customMatch!.code, '5150');
      expect(customMatch.confidence, greaterThan(0.95));

      final draft = BayanSmartAiEngine.parseNaturalLanguageEntry(
        'مصاريف تغليف 300',
        books.accounts,
        books: books,
        profile: customProfile,
      );
      expect(draft, isNotNull);
      expect(draft!.debitCode, '5150');
      expect(
          draft.creditCode, '1020'); // from customInstructions mentioning بنكك
    });

    test(
        'Security: consent gate, input sanitization, bounded amounts, and rule validation',
        () {
      final books = AccountingBooks.withDefaults();
      const noConsent = AiUserProfile(enabled: true, consentAccepted: false);
      expect(
        BayanSmartAiEngine.suggestAccountForDescription(
            'دفع إيجار', books.accounts,
            profile: noConsent),
        isNull,
      );
      expect(
        BayanSmartAiEngine.parseNaturalLanguageEntry(
            'دفع إيجار 500', books.accounts,
            profile: noConsent),
        isNull,
      );

      // Absurd / overflow amount rejected
      expect(BayanSmartAiEngine.extractAmount('999999999999999999'), isNull);
      expect(BayanSmartAiEngine.extractAmount('0'), isNull);

      // Control characters stripped & length bounded
      final clean =
          BayanSmartAiEngine.sanitizeInput('hello\x00\x07world', maxLen: 8);
      expect(clean, 'hello w');

      // Malformed custom rule code rejected; valid code accepted
      const rulesProfile = AiUserProfile(
        customMappingsText: 'a=5150, badcode=51 50; drop table, تغليف=5150',
      );
      final parsed = rulesProfile.parsedMappings();
      expect(parsed.containsKey('a'), isFalse); // keyword < 2 chars rejected
      expect(parsed.containsKey('badcode'), isFalse); // invalid code rejected
      expect(parsed['تغليف'], '5150');

      expect(SmartProcessingTerms.fullTermsAr,
          contains('ليست نموذج ذكاء اصطناعي'));
      expect(SmartProcessingTerms.fullTermsEn, contains('NOT a cloud AI/LLM'));
    });

    test(
        'Sensitivity levels adjust confidence cutoff and Z-score outlier threshold',
        () {
      const cons = AiUserProfile(sensitivityLevel: 'conservative');
      const bal = AiUserProfile(sensitivityLevel: 'balanced');
      const agg = AiUserProfile(sensitivityLevel: 'aggressive');

      expect(cons.minConfidence, greaterThan(bal.minConfidence));
      expect(bal.minConfidence, greaterThan(agg.minConfidence));
      expect(cons.zScoreThreshold, greaterThan(bal.zScoreThreshold));
      expect(bal.zScoreThreshold, greaterThan(agg.zScoreThreshold));
    });
  });
}
