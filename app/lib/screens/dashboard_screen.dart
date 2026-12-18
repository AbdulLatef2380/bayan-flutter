import 'dart:math' as math;

import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../widgets/bayan_charts.dart';
import '../widgets/bayan_ui.dart';
import '../theme/bayan_theme.dart';

/// Explanatory copy for each KPI tile, shown as a [Tooltip] on long-press/hover
/// so the numbers are self-explanatory instead of bare figures.
class _KpiExplainer {
  const _KpiExplainer(this.ar, this.en);
  final String ar;
  final String en;
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const String _titleAr = 'لوحة المؤشرات المالية';
  static const String _titleEn = 'Executive Dashboard';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider).valueOrNull;
    final invoices = ref.watch(invoicesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final theme = Theme.of(context);
    final sem = BayanSemanticColors.of(context);

    if (books == null) {
      return Scaffold(
        appBar: AppBar(title: Text(isAr ? _titleAr : _titleEn)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final m = buildDashboardMetrics(books: books, invoices: invoices);

    Widget kpiTile(
      String title,
      double value,
      Color color,
      IconData icon,
      _KpiExplainer explain,
    ) {
      return Tooltip(
        message: isAr ? explain.ar : explain.en,
        triggerMode: TooltipTriggerMode.longPress,
        child: KpiCard(
          label: title,
          value: settings.fmtNum(money(value, cur: settings.cur)),
          icon: icon,
          color: color,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? _titleAr : _titleEn),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(booksProvider),
        child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.sizeOf(context).width >= 700 ? 4 : 2,
            childAspectRatio: 1.5,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              kpiTile(
                isAr ? 'السيولة النقدية' : 'Cash & Bank',
                m.cashBalance,
                sem.success,
                Icons.account_balance_wallet_outlined,
                const _KpiExplainer(
                  'إجمالي ما تملكه الآن في الصندوق والحسابات البنكية.',
                  'Everything you currently hold in cash and bank accounts.',
                ),
              ),
              kpiTile(
                isAr ? 'الإيرادات' : 'Revenue',
                m.totalRevenue,
                theme.colorScheme.primary,
                Icons.trending_up_outlined,
                const _KpiExplainer(
                  'إجمالي المبيعات والإيرادات المرحّلة في الدفاتر.',
                  'Total sales & revenue posted to the books.',
                ),
              ),
              kpiTile(
                isAr ? 'المصروفات' : 'Expenses',
                m.totalExpenses,
                sem.warning,
                Icons.trending_down_outlined,
                const _KpiExplainer(
                  'إجمالي المصروفات والتكاليف المرحّلة في الدفاتر.',
                  'Total expenses & costs posted to the books.',
                ),
              ),
              kpiTile(
                isAr ? 'صافي الربح' : 'Net Profit',
                m.netProfit,
                m.netProfit >= 0 ? sem.success : sem.danger,
                Icons.pie_chart_outline,
                const _KpiExplainer(
                  'الإيرادات ناقص المصروفات لنفس الفترة (الربح أو الخسارة).',
                  'Revenue minus expenses for the same period (profit or loss).',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isAr ? 'الإيرادات مقابل المصروفات (شهرياً)' : 'Monthly Revenue vs Expenses',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      Tooltip(
                        message: isAr
                            ? 'يقارن إجمالي الإيرادات والمصروفات المرحّلة لكل شهر لإظهار اتجاه الأداء.'
                            : 'Compares posted revenue vs expenses per month to surface the performance trend.',
                        child: Icon(Icons.info_outlined, size: 18, color: theme.hintColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (m.monthlySeries.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(isAr ? 'لا توجد بيانات شهرية بعد.' : 'No monthly data yet.'),
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: 180,
                      child: CustomPaint(
                        size: const Size(double.infinity, 180),
                        painter: _RevExpChartPainter(
                          series: m.monthlySeries,
                          revColor: theme.colorScheme.primary,
                          expColor: sem.warning,
                          labelColor: theme.textTheme.bodySmall?.color ?? theme.hintColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 16,
                      children: [
                        _ChartLegendItem(color: theme.colorScheme.primary, label: isAr ? 'الإيرادات' : 'Revenue'),
                        _ChartLegendItem(color: sem.warning, label: isAr ? 'المصروفات' : 'Expenses'),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (m.monthlySeries.length >= 2)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'منحنى صافي الربح الشهري' : 'Monthly Net Profit Trend',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    NetProfitTrendChart(series: m.monthlySeries),
                  ],
                ),
              ),
            ),
          if (m.totalRevenue > 0 || m.totalExpenses > 0) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'نسبة الإيرادات إلى المصروفات' : 'Revenue vs Expenses Ratio',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    DonutBreakdownChart(
                      centerTitle: isAr ? 'التشغيل' : 'Operating',
                      centerSubtitle: settings.cur,
                      slices: [
                        DonutSlice(
                          label: isAr ? 'الإيرادات' : 'Revenue',
                          value: m.totalRevenue,
                          color: theme.colorScheme.primary,
                        ),
                        DonutSlice(
                          label: isAr ? 'المصروفات' : 'Expenses',
                          value: m.totalExpenses,
                          color: sem.warning,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'أعلى العملاء مبيعاً' : 'Top Customers',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  if (m.topCustomers.isEmpty)
                    Text(isAr ? 'لا توجد فواتير مبيعات بعد.' : 'No sales invoices yet.')
                  else
                    ...m.topCustomers.map((c) {
                      final maxTot = m.topCustomers.first.total <= 0 ? 1.0 : m.topCustomers.first.total;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(settings.fmtNum(money(c.total, cur: settings.cur))),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(value: (c.total / maxTot).clamp(0.0, 1.0)),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Small colored-dot + label pair used under a chart to explain which
/// series each color represents.
class _ChartLegendItem extends StatelessWidget {
  const _ChartLegendItem({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _RevExpChartPainter extends CustomPainter {
  final List<MonthlyRevExp> series;
  final Color revColor;
  final Color expColor;
  final Color labelColor;

  _RevExpChartPainter({
    required this.series,
    required this.revColor,
    required this.expColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    final maxVal = series.fold<double>(
      1.0,
      (m, s) => math.max(m, math.max(s.revenue, s.expenses)),
    );
    final chartH = size.height - 26;
    final groupW = size.width / series.length;
    final barW = math.min(18.0, groupW * 0.28);

    final revPaint = Paint()..color = revColor;
    final expPaint = Paint()..color = expColor;

    for (var i = 0; i < series.length; i++) {
      final s = series[i];
      final cx = (i + 0.5) * groupW;
      final rh = (s.revenue / maxVal) * chartH;
      final eh = (s.expenses / maxVal) * chartH;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - barW - 2, chartH - rh, barW, rh),
          const Radius.circular(4),
        ),
        revPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx + 2, chartH - eh, barW, eh),
          const Radius.circular(4),
        ),
        expPaint,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: s.month.length >= 7 ? s.month.substring(5) : s.month,
          style: TextStyle(fontSize: 10, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _RevExpChartPainter oldDelegate) => oldDelegate.series != series;
}
