/// De-identified Arabic/English descriptions with the expected account code on
/// the *default* chart of accounts, or null when the engine must abstain.
/// Used by the Phase 1 acceptance tests and as the Phase 0 reference set.
const List<(String, String?)> kAiClassificationFixtures = [
  ('دفع إيجار المحل لشهر ديسمبر', '5100'),
  ('Office rent for December', '5100'),
  ('صرف رواتب الموظفين', '5110'),
  ('Monthly staff salary payment', '5110'),
  ('فاتورة الكهرباء والمياه', '5120'),
  ('Internet subscription', '5120'),
  ('شراء بنزين للمولد', '5150'),
  ('Fuel for delivery van', '5150'),
  ('مصاريف متفرقة', '5150'),
  ('مبيعات اليوم نقدا', '4010'),
  ('Sales invoice 1042', '4010'),
  ('عمولة وساطة', '4100'),
  ('Consulting services income', '4100'),
  ('إهلاك السيارة', '5130'),
  ('شراء بضاعة من المورد', '5010'),
  ('جرد المخزون', '1200'),
  ('شراء لابتوب', '1500'),
  ('سداد ضريبة القيمة المضافة', '2300'),
  ('تحويل بنكي', '1020'),
  // Abstention cases: nothing recognisable, or conflicting evidence.
  ('xyz abc', null),
  ('ايجار وكهرباء', null),
  ('شراء وقود للسيارة', null),
];
