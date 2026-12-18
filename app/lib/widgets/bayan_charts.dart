import 'dart:math' as math;

import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';

import '../theme/bayan_theme.dart';

class DonutSlice {
  final String label;
  final double value;
  final Color color;

  const DonutSlice({
    required this.label,
    required this.value,
    required this.color,
  });
}

/// Interactive-style Donut Chart with color-coded legend.
class DonutBreakdownChart extends StatelessWidget {
  final List<DonutSlice> slices;
  final String centerTitle;
  final String centerSubtitle;

  const DonutBreakdownChart({
    super.key,
    required this.slices,
    required this.centerTitle,
    this.centerSubtitle = '',
  });

  @override
  Widget build(BuildContext context) {
    final valid = slices.where((s) => s.value > 0).toList();
    final total = valid.fold<double>(0, (sum, s) => sum + s.value);
    final theme = Theme.of(context);
    if (valid.isEmpty || total <= 0) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(140, 140),
                painter: _DonutChartPainter(slices: valid, total: total),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerTitle,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  if (centerSubtitle.isNotEmpty)
                    Text(
                      centerSubtitle,
                      style: theme.textTheme.labelSmall,
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: valid.map((s) {
              final pct = (s.value / total) * 100.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${pct.toStringAsFixed(1)}%',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<DonutSlice> slices;
  final double total;

  _DonutChartPainter({required this.slices, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;
    final rect = Rect.fromCircle(center: center, radius: radius);
    var startAngle = -math.pi / 2;

    for (final s in slices) {
      final sweep = (s.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 20
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep - 0.03, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter old) =>
      old.slices != slices || old.total != total;
}

/// 3-month revenue/expense projection chart; the shaded range is drawn only
/// when it was sized and coverage-tested from past errors.
class ForecastLineChart extends StatelessWidget {
  final List<SmartForecastPoint> points;
  final bool isAr;

  const ForecastLineChart({
    super.key,
    required this.points,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = BayanSemanticColors.of(context);
    final labelColor = Theme.of(context).textTheme.bodySmall?.color ?? cs.onSurfaceVariant;
    if (points.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          children: [
            _LegendDot(color: cs.primary, label: isAr ? 'الإيرادات المتوقعة' : 'Projected Revenue'),
            _LegendDot(color: sem.warning, label: isAr ? 'المصروفات المتوقعة' : 'Projected Expenses'),
            if (points.every((p) => p.hasBand))
              _LegendDot(
                color: cs.primary.withOpacity(0.25),
                label: isAr
                    ? 'نطاق ${(points.first.bandLevel * 100).toStringAsFixed(0)}% (من أخطاء تاريخية)'
                    : '${(points.first.bandLevel * 100).toStringAsFixed(0)}% range (from past errors)',
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 170,
          child: CustomPaint(
            size: const Size(double.infinity, 170),
            painter: _ForecastChartPainter(
              points: points,
              isAr: isAr,
              revColor: cs.primary,
              expColor: sem.warning,
              labelColor: labelColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _ForecastChartPainter extends CustomPainter {
  final List<SmartForecastPoint> points;
  final bool isAr;
  final Color revColor;
  final Color expColor;
  final Color labelColor;

  _ForecastChartPainter({
    required this.points,
    required this.isAr,
    required this.revColor,
    required this.expColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const leftPad = 14.0;
    const rightPad = 14.0;
    const topPad = 14.0;
    const bottomPad = 26.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    var maxVal = 1.0;
    for (final p in points) {
      maxVal = math.max(
          maxVal,
          math.max(math.max(p.hasBand ? p.confidenceHigh : 0.0, p.projectedRevenue),
              p.projectedExpenses));
    }

    double xAt(int i) => points.length == 1
        ? leftPad + chartW / 2
        : leftPad + (i / (points.length - 1)) * chartW;
    double yAt(double v) => topPad + chartH - (v / maxVal).clamp(0.0, 1.0) * chartH;

    // Gridlines
    final gridPaint = Paint()
      ..color = labelColor.withOpacity(0.18)
      ..strokeWidth = 1;
    for (var g = 0; g <= 3; g++) {
      final y = topPad + (g / 3) * chartH;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
    }

    // Range polygon — only when every point has a measured range.
    if (points.length >= 2 && points.every((p) => p.hasBand)) {
      final bandPath = Path()..moveTo(xAt(0), yAt(points[0].confidenceHigh));
      for (var i = 1; i < points.length; i++) {
        bandPath.lineTo(xAt(i), yAt(points[i].confidenceHigh));
      }
      for (var i = points.length - 1; i >= 0; i--) {
        bandPath.lineTo(xAt(i), yAt(points[i].confidenceLow));
      }
      bandPath.close();
      canvas.drawPath(bandPath, Paint()..color = revColor.withOpacity(0.14));
    }

    // Expense line
    final expPath = Path();
    final revPath = Path();
    for (var i = 0; i < points.length; i++) {
      final x = xAt(i);
      final yExp = yAt(points[i].projectedExpenses);
      final yRev = yAt(points[i].projectedRevenue);
      if (i == 0) {
        expPath.moveTo(x, yExp);
        revPath.moveTo(x, yRev);
      } else {
        expPath.lineTo(x, yExp);
        revPath.lineTo(x, yRev);
      }
    }

    canvas.drawPath(
      expPath,
      Paint()
        ..color = expColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawPath(
      revPath,
      Paint()
        ..color = revColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );

    // Dots & X labels
    for (var i = 0; i < points.length; i++) {
      final x = xAt(i);
      canvas.drawCircle(Offset(x, yAt(points[i].projectedRevenue)), 4.2, Paint()..color = revColor);
      canvas.drawCircle(Offset(x, yAt(points[i].projectedExpenses)), 3.5, Paint()..color = expColor);

      final tp = TextPainter(
        text: TextSpan(
          text: isAr ? points[i].labelAr : points[i].labelEn,
          style: TextStyle(fontSize: 10.5, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - bottomPad + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _ForecastChartPainter old) =>
      old.points != points ||
      old.isAr != isAr ||
      old.revColor != revColor ||
      old.expColor != expColor ||
      old.labelColor != labelColor;
}

/// Monthly Net Profit Area/Line Trend Chart.
class NetProfitTrendChart extends StatelessWidget {
  final List<MonthlyRevExp> series;

  const NetProfitTrendChart({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = BayanSemanticColors.of(context);
    final labelColor = Theme.of(context).textTheme.bodySmall?.color ?? cs.onSurfaceVariant;
    if (series.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 150,
      child: CustomPaint(
        size: const Size(double.infinity, 150),
        painter: _NetProfitTrendPainter(
          series: series,
          labelColor: labelColor,
          positiveColor: sem.success,
          negativeColor: sem.danger,
        ),
      ),
    );
  }
}

class _NetProfitTrendPainter extends CustomPainter {
  final List<MonthlyRevExp> series;
  final Color labelColor;
  final Color positiveColor;
  final Color negativeColor;

  _NetProfitTrendPainter({
    required this.series,
    required this.labelColor,
    required this.positiveColor,
    required this.negativeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    const leftPad = 12.0;
    const rightPad = 12.0;
    const topPad = 12.0;
    const bottomPad = 24.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    final nets = series.map((s) => s.revenue - s.expenses).toList();
    var minV = nets.reduce(math.min);
    var maxV = nets.reduce(math.max);
    if (minV > 0) minV = 0;
    if (maxV < 0) maxV = 0;
    final span = (maxV - minV).abs() < 1e-6 ? 1.0 : (maxV - minV);

    double xAt(int i) => series.length == 1
        ? leftPad + chartW / 2
        : leftPad + (i / (series.length - 1)) * chartW;
    double yAt(double v) => topPad + chartH - ((v - minV) / span) * chartH;

    final zeroY = yAt(0);
    canvas.drawLine(
      Offset(leftPad, zeroY),
      Offset(size.width - rightPad, zeroY),
      Paint()
        ..color = labelColor.withOpacity(0.35)
        ..strokeWidth = 1,
    );

    final linePath = Path();
    final areaPath = Path()..moveTo(xAt(0), zeroY);
    for (var i = 0; i < nets.length; i++) {
      final x = xAt(i);
      final y = yAt(nets[i]);
      if (i == 0) {
        linePath.moveTo(x, y);
      } else {
        linePath.lineTo(x, y);
      }
      areaPath.lineTo(x, y);
    }
    areaPath.lineTo(xAt(nets.length - 1), zeroY);
    areaPath.close();

    final lastNet = nets.last;
    final accent = lastNet >= 0 ? positiveColor : negativeColor;
    canvas.drawPath(areaPath, Paint()..color = accent.withOpacity(0.16));
    canvas.drawPath(
      linePath,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    for (var i = 0; i < nets.length; i++) {
      final x = xAt(i);
      final y = yAt(nets[i]);
      canvas.drawCircle(Offset(x, y), 3.8, Paint()..color = nets[i] >= 0 ? positiveColor : negativeColor);

      final lbl = series[i].month.length >= 7 ? series[i].month.substring(5) : series[i].month;
      final tp = TextPainter(
        text: TextSpan(text: lbl, style: TextStyle(fontSize: 10, color: labelColor)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - bottomPad + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _NetProfitTrendPainter old) =>
      old.series != series ||
      old.labelColor != labelColor ||
      old.positiveColor != positiveColor ||
      old.negativeColor != negativeColor;
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11.5)),
      ],
    );
  }
}
