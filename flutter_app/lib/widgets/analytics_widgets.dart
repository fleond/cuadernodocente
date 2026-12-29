import 'dart:math';
import 'package:flutter/material.dart';

/// Arco semicircular de progreso (inspirado en UI Analytics moderna).
class SemiCircleGauge extends StatelessWidget {
  final double progress; // 0.0 .. 1.0
  final String centerValue;
  final String caption;
  final Color color;
  final Color trackColor;

  const SemiCircleGauge({
    super.key,
    required this.progress,
    required this.centerValue,
    required this.caption,
    required this.color,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 122,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(200, 110),
            painter: _SemiArcPainter(
              progress: progress.clamp(0.0, 1.0),
              color: color,
              trackColor: trackColor,
            ),
          ),
          Positioned(
            bottom: 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerValue,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  caption,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SemiArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  _SemiArcPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 8);
    final radius = min(size.width / 2 - 14, size.height - 16);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, pi, pi, false, trackPaint);

    final valuePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, pi, pi * progress, false, valuePaint);
  }

  @override
  bool shouldRepaint(covariant _SemiArcPainter old) =>
      old.progress != progress || old.color != color || old.trackColor != trackColor;
}

class DonutSegment {
  final String label;
  final double value;
  final Color color;

  const DonutSegment({
    required this.label,
    required this.value,
    required this.color,
  });
}

/// Gráfico de dona con leyenda (inspirado en UI Analytics moderna).
class DonutStatsCard extends StatelessWidget {
  final String title;
  final String centerLabel;
  final String centerSub;
  final List<DonutSegment> segments;

  const DonutStatsCard({
    super.key,
    required this.title,
    required this.centerLabel,
    required this.centerSub,
    required this.segments,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(104, 104),
                        painter: _DonutPainter(
                          segments: segments,
                          emptyColor: cs.surfaceContainerHighest,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            centerLabel,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            centerSub,
                            style: const TextStyle(fontSize: 10),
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
                    children: segments.map((s) {
                      final pct = total > 0 ? ((s.value / total) * 100).round() : 0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: s.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.label,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${s.value.round()} ($pct%)',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutSegment> segments;
  final Color emptyColor;

  _DonutPainter({required this.segments, required this.emptyColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 10;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = segments.fold<double>(0, (a, s) => a + s.value);

    if (total <= 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = emptyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14,
      );
      return;
    }

    var start = -pi / 2;
    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final sweep = (seg.value / total) * 2 * pi;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = seg.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => true;
}

/// Barra horizontal segmentada o fluida (se adapta a Moderno y Cuaderno Tinta).
class CategoryBarRow extends StatelessWidget {
  final String label;
  final double? average; // 1.0 .. 5.0
  final Color color;
  final bool segmented;

  const CategoryBarRow({
    super.key,
    required this.label,
    required this.average,
    required this.color,
    this.segmented = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ratio = average == null ? 0.0 : (average! / 5.0).clamp(0.0, 1.0);
    final valTxt =
        average == null ? '–' : average!.toStringAsFixed(1).replaceAll('.', ',');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: segmented
                ? Row(
                    children: List.generate(5, (i) {
                      final filled = average != null && average! >= (i + 1) - 0.3;
                      return Expanded(
                        child: Container(
                          height: 9,
                          margin: EdgeInsets.only(right: i < 4 ? 3 : 0),
                          decoration: BoxDecoration(
                            color: filled ? color : Colors.transparent,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: color, width: 1),
                          ),
                        ),
                      );
                    }),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 9,
                      backgroundColor: cs.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 34,
            child: Text(
              valTxt,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Círculo de progreso minimalista estilo Cuaderno Tinta (Imagen 3).
class MinimalProgressCircle extends StatelessWidget {
  final String title;
  final String centerText;
  final double progress;
  final Color color;

  const MinimalProgressCircle({
    super.key,
    required this.title,
    required this.centerText,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 68,
          height: 68,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                strokeWidth: 4,
                backgroundColor: cs.outlineVariant.withValues(alpha: 0.4),
                valueColor: AlwaysStoppedAnimation(color),
              ),
              Text(
                centerText,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Gráfico de evolución por periodos (P1 → P2 → P3 → P4) con línea de nota mínima aprobatoria.
class PeriodEvolutionChart extends StatelessWidget {
  final String title;
  final List<({String label, double? value})> points;
  final double minGrade;
  final double maxGrade;
  final double passGrade;
  final Color accentColor;

  const PeriodEvolutionChart({
    super.key,
    required this.title,
    required this.points,
    required this.minGrade,
    required this.maxGrade,
    required this.passGrade,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasAny = points.any((p) => p.value != null);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  'Mín. ${passGrade.toStringAsFixed(1).replaceAll('.', ',')}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: cs.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!hasAny)
              Text(
                'Aún no hay calificaciones registradas en los periodos.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else ...[
              SizedBox(
                height: 148,
                width: double.infinity,
                child: CustomPaint(
                  painter: _PeriodLinePainter(
                    points: points,
                    minGrade: minGrade,
                    maxGrade: maxGrade,
                    passGrade: passGrade,
                    lineColor: accentColor,
                    passColor: cs.error,
                    gridColor: cs.outlineVariant.withValues(alpha: 0.55),
                    textColor: cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: points.map((p) {
                  final low = p.value != null && p.value! < passGrade;
                  return Column(
                    children: [
                      Text(
                        p.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        p.value == null
                            ? '–'
                            : p.value!.toStringAsFixed(1).replaceAll('.', ','),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: p.value == null
                              ? cs.onSurfaceVariant
                              : (low ? cs.error : accentColor),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodLinePainter extends CustomPainter {
  final List<({String label, double? value})> points;
  final double minGrade;
  final double maxGrade;
  final double passGrade;
  final Color lineColor;
  final Color passColor;
  final Color gridColor;
  final Color textColor;

  _PeriodLinePainter({
    required this.points,
    required this.minGrade,
    required this.maxGrade,
    required this.passGrade,
    required this.lineColor,
    required this.passColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final span = (maxGrade - minGrade).abs();
    if (span <= 0 || points.isEmpty) return;
    const padL = 26.0;
    const padR = 16.0;
    const padT = 14.0;
    const padB = 14.0;
    final chartW = (size.width - padL - padR).clamp(20.0, double.infinity);
    final chartH = (size.height - padT - padB).clamp(20.0, double.infinity);

    double yFor(double v) {
      final norm = ((v - minGrade) / span).clamp(0.0, 1.0);
      return padT + chartH * (1.0 - norm);
    }

    double xFor(int idx) {
      if (points.length == 1) return padL + chartW / 2;
      return padL + (chartW * idx / (points.length - 1));
    }

    // Líneas horizontales guía (min, mid, max)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final v in [minGrade, (minGrade + maxGrade) / 2, maxGrade]) {
      final y = yFor(v);
      canvas.drawLine(Offset(padL, y), Offset(padL + chartW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: v.toStringAsFixed(0),
          style: TextStyle(fontSize: 9.5, color: textColor.withValues(alpha: 0.65)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(2, y - tp.height / 2));
    }

    // Línea punteada de aprobación
    final passY = yFor(passGrade);
    final passPaint = Paint()
      ..color = passColor.withValues(alpha: 0.7)
      ..strokeWidth = 1.4;
    for (double x = padL; x < padL + chartW; x += 8) {
      canvas.drawLine(
        Offset(x, passY),
        Offset((x + 4).clamp(padL, padL + chartW), passY),
        passPaint,
      );
    }

    // Polilínea de notas
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    var started = false;
    final dotOffsets = <({Offset pos, bool low})>[];
    for (var i = 0; i < points.length; i++) {
      final v = points[i].value;
      if (v == null) {
        started = false;
        continue;
      }
      final pt = Offset(xFor(i), yFor(v));
      dotOffsets.add((pos: pt, low: v < passGrade));
      if (!started) {
        path.moveTo(pt.dx, pt.dy);
        started = true;
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(path, linePaint);

    // Puntos
    for (final d in dotOffsets) {
      canvas.drawCircle(
        d.pos,
        5.5,
        Paint()..color = d.low ? passColor : lineColor,
      );
      canvas.drawCircle(
        d.pos,
        2.5,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PeriodLinePainter old) => true;
}
