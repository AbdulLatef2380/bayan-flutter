import 'dart:math' as math;

import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../widgets/bayan_charts.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider).valueOrNull;
    final invoices = ref.watch(invoicesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final theme = Theme.of(context);

    if (books == null) {
      return Scaffold(
        appBar: AppBar(title: Text(isAr ? 'لوحة المؤشرات المالية' : 'Financial Dashboard')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final m = buildDashboardMetrics(books: books, invoices: invoices);

    Widget kpiCard(String title, double value, Color color, IconData icon) => Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                    Expanded(child: Text(title, style: theme.textTheme.labelMedium, overflow: TextOverflow.ellipsis)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  settings.fmtNum(money(value, cur: settings.cur)),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color),
                ),
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'لوحة المؤشرات المالية' : 'Executive Dashboard'),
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
            childAspectRatio: 1.8,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              kpiCard(isAr ? 'السيولة النقدية' : 'Cash & Bank', m.cashBalance, Colors.green, Icons.account_balance_wallet),
              kpiCard(isAr ? 'الإيرادات' : 'Revenue', m.totalRevenue, theme.colorScheme.primary, Icons.trending_up),
              kpiCard(isAr ? 'المصروفات' : 'Expenses', m.totalExpenses, Colors.orange, Icons.trending_down),
              kpiCard(isAr ? 'صافي الربح' : 'Net Profit', m.netProfit,
                  m.netProfit >= 0 ? Colors.teal : Colors.red, Icons.pie_chart_outline),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'الإيرادات مقابل المصروفات (شهرياً)' : 'Monthly Revenue vs Expenses',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  if (m.monthlySeries.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(isAr ? 'لا توجد بيانات شهرية بعد.' : 'No monthly data yet.'),
                      ),
                    )
                  else
                    SizedBox(
                      height: 180,
                      child: CustomPaint(
                        size: const Size(double.infinity, 180),
                        painter: _RevExpChartPainter(
                          series: m.monthlySeries,
                          revColor: theme.colorScheme.primary,
                          expColor: Colors.orange,
                          labelColor: theme.textTheme.bodySmall?.color ?? Colors.grey,
                        ),
                      ),
                    ),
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
                          color: Colors.orange,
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
