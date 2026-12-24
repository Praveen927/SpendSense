import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Cumulative spending pace line chart (today = solid line + dot,
/// rest of month = dashed forecast). Matches the home chart in idea.html.
class PaceLineChart extends StatelessWidget {
  final List<double> cumulative; // one value per day of the month so far
  final int daysInMonth;
  final double? monthlyBudget;

  const PaceLineChart({
    super.key,
    required this.cumulative,
    required this.daysInMonth,
    this.monthlyBudget,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      width: double.infinity,
      child: CustomPaint(
        painter: _PacePainter(
          cumulative: cumulative,
          daysInMonth: daysInMonth,
          monthlyBudget: monthlyBudget,
        ),
      ),
    );
  }
}

class _PacePainter extends CustomPainter {
  final List<double> cumulative;
  final int daysInMonth;
  final double? monthlyBudget;

  _PacePainter({
    required this.cumulative,
    required this.daysInMonth,
    this.monthlyBudget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 6.0;
    const right = 36.0; // space for y labels
    const top = 8.0;
    const bottom = 18.0; // space for x labels
    final chartW = size.width - left - right;
    final chartH = size.height - top - bottom;
    if (chartW <= 0 || chartH <= 0) return;

    final spent = cumulative.isEmpty ? 0.0 : cumulative.last;
    final projected = daysInMonth > 0 ? spent / cumulative.length * daysInMonth : 0.0;
    final maxValue = math.max(
      math.max(spent, monthlyBudget ?? 0),
      math.max(projected, 1),
    ) * 1.15;

    double xFor(double day) => left + (day - 1) / math.max(1, daysInMonth - 1) * chartW;
    double yFor(double value) => top + chartH - (value / maxValue) * chartH;

    // Grid lines.
    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = top + chartH * i / 3;
      canvas.drawLine(Offset(left, y), Offset(left + chartW, y), grid);
    }

    // Y axis labels.
    for (var i = 0; i <= 3; i++) {
      final y = top + chartH * i / 3;
      final value = maxValue * (1 - i / 3);
      _label(canvas, _shortInr(value), Offset(left + chartW + 6, y - 6),
          color: AppColors.faint, size: 9);
    }

    if (cumulative.isEmpty) return;

    // Solid line for actual days.
    final actual = Path();
    for (var i = 0; i < cumulative.length; i++) {
      final pt = Offset(xFor(i + 1), yFor(cumulative[i]));
      if (i == 0) {
        actual.moveTo(pt.dx, pt.dy);
      } else {
        actual.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      actual,
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    final todayPt = Offset(xFor(cumulative.length.toDouble()),
        yFor(cumulative.last));
    canvas.drawCircle(todayPt, 4, Paint()..color = AppColors.text);
    canvas.drawCircle(
      todayPt,
      4,
      Paint()
        ..color = AppColors.bg
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Dashed forecast to end of month.
    final forecastEnd = Offset(xFor(daysInMonth.toDouble()), yFor(projected));
    _dashedLine(canvas, todayPt, forecastEnd,
        Paint()
          ..color = AppColors.muted
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round);

    // X axis labels.
    _label(canvas, '1', Offset(left, top + chartH + 4),
        color: AppColors.faint, size: 9);
    _label(canvas, '${(daysInMonth / 4).round()}', Offset(left + chartW * .25, top + chartH + 4),
        color: AppColors.faint, size: 9);
    _label(canvas, '${cumulative.length}', Offset(todayPt.dx - 6, top + chartH + 4),
        color: AppColors.muted, size: 9);
    _label(canvas, '$daysInMonth', Offset(left + chartW - 12, top + chartH + 4),
        color: AppColors.faint, size: 9);
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    const dash = 5.0;
    const gap = 4.0;
    var d = 0.0;
    while (d < total) {
      final end = math.min(d + dash, total);
      canvas.drawLine(a + dir * d, a + dir * end, paint);
      d += dash + gap;
    }
  }

  void _label(Canvas canvas, String text, Offset offset,
      {required Color color, required double size}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontFamily: 'Inter'),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  String _shortInr(double value) {
    if (value >= 100000) return '₹${(value / 100000).toStringAsFixed(1)}L';
    if (value >= 1000) return '₹${(value / 1000).round()}k';
    return '₹${value.round()}';
  }

  @override
  bool shouldRepaint(covariant _PacePainter old) =>
      old.cumulative != cumulative ||
      old.daysInMonth != daysInMonth ||
      old.monthlyBudget != monthlyBudget;
}

/// Donut chart for category breakdown.
class DonutSlice {
  final double value;
  final Color color;
  const DonutSlice(this.value, this.color);
}

class DonutChart extends StatelessWidget {
  final List<DonutSlice> slices;
  final Widget? center;

  const DonutChart({super.key, required this.slices, this.center});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      height: 130,
      child: CustomPaint(
        painter: _DonutPainter(slices),
        child: Center(child: center),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutSlice> slices;
  _DonutPainter(this.slices);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const stroke = 14.0;
    final total = slices.fold<double>(0, (s, e) => s + e.value);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = AppColors.border;
    canvas.drawArc(rect.deflate(stroke / 2), 0, math.pi * 2, false, paint);

    if (total <= 0) return;
    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = s.value / total * math.pi * 2;
      paint.color = s.color;
      canvas.drawArc(rect.deflate(stroke / 2), start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices;
}
