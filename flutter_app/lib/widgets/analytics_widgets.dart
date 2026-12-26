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
