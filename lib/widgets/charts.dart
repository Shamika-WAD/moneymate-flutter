import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import '../util/format.dart';

class ChartBar {
  const ChartBar(this.label, this.value);
  final String label;
  final double value;
}

class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.bars, this.unit = 'LKR', this.height = 190});
  final List<ChartBar> bars;
  final String unit;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarPainter(
          bars: bars,
          unit: unit,
          barColor: kTeal,
          gridColor: lineColor(context),
          labelColor: mutedColor(context),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.bars,
    required this.unit,
    required this.barColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<ChartBar> bars;
  final String unit;
  final Color barColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double left = 46, right = 8, top = 10, bottom = 26;
    final double plotW = size.width - left - right;
    final double plotH = size.height - top - bottom;
    if (plotW <= 0 || plotH <= 0 || bars.isEmpty) return;

    double maxV = 0;
    for (final b in bars) {
      if (b.value > maxV) maxV = b.value;
    }
    if (maxV <= 0) maxV = 1000;
    final double magnitude = math.pow(10, (math.log(maxV) / math.ln10).floor()).toDouble();
    final double yMax = (maxV / magnitude).ceil() * magnitude;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (final double g in <double>[0, yMax / 2, yMax]) {
      final double y = top + plotH - (g / yMax) * plotH;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), gridPaint);
      final String text = g == 0 ? unit.trim() : fmtAmount(g.round());
      _drawText(canvas, text, Offset(left - 6, y - 5), labelColor, 9, alignRight: true);
    }

    final double slot = plotW / bars.length;
    final double barW = (slot * 0.62).clamp(2.0, 20.0);
    final barPaint = Paint()..color = barColor;

    for (var i = 0; i < bars.length; i++) {
      if (bars[i].value <= 0) continue;
      final double h = (bars[i].value / yMax) * plotH;
      final double cx = left + slot * (i + 0.5);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - barW / 2, top + plotH - h, barW, math.max(h, 2)),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(rrect, barPaint);
    }

    final int everyN = math.max(1, (bars.length / 8).ceil());
    for (var i = 0; i < bars.length; i++) {
      if (i % everyN != 0 && i != bars.length - 1) continue;
      final double cx = left + slot * (i + 0.5);
      _drawText(canvas, bars[i].label, Offset(cx, size.height - bottom + 8), labelColor, 9.5);
    }
  }

  void _drawText(Canvas canvas, String text, Offset pos, Color color, double size,
      {bool alignRight = false}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
    )..layout();
    final double dx = alignRight ? pos.dx - tp.width : pos.dx - tp.width / 2;
    tp.paint(canvas, Offset(dx, pos.dy));
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.bars != bars || old.barColor != barColor || old.labelColor != labelColor;
}

class DonutSegment {
  const DonutSegment(this.color, this.value);
  final Color color;
  final double value;
}

class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.segments, this.size = 132});
  final List<DonutSegment> segments;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DonutPainter(segments: segments, trackColor: lineColor(context)),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.segments, required this.trackColor});
  final List<DonutSegment> segments;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double stroke = 20;
    final double radius = size.width / 2 - stroke / 2;
    final Rect rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    canvas.drawCircle(rect.center, radius, trackPaint);

    final double total =
        segments.fold<double>(0, (sum, s) => sum + (s.value <= 0 ? 0 : s.value));
    if (total <= 0) return;

    double start = -math.pi / 2;
    for (final s in segments) {
      if (s.value <= 0) continue;
      final double sweep = (s.value / total) * 2 * math.pi;
      final Paint p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = s.color;
      // small gap between slices
      final double gap = sweep > 0.06 ? 0.02 : 0;
      canvas.drawArc(rect, start + gap, sweep - gap * 2, false, p);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.segments != segments;
}
