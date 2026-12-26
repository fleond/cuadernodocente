import 'dart:math';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

class RouletteScreen extends StatefulWidget {
  final AppController ctrl;

  const RouletteScreen({super.key, required this.ctrl});

  @override
  State<RouletteScreen> createState() => _RouletteScreenState();
}

class _RouletteScreenState extends State<RouletteScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  Animation<double>? _rotAnim;
  double _currentAngle = 0;
  bool _onlyPresent = true;
  bool _noRepeat = true;
  String _gradeTarget = 'part'; // part | act
  final Set<String> _doneIds = {};
  List<Student> _wheelPool = [];
  Student? _winner;
  String? _savedInfo;
  final _customCtrl = TextEditingController();

  AppController get ctrl => widget.ctrl;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _anim.addListener(() {
      if (_rotAnim != null) {
        setState(() => _currentAngle = _rotAnim!.value);
      }
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _customCtrl.dispose();
    super.dispose();
  }

  List<Student> _availablePool() {
    return ctrl.currentStudents.where((s) {
      if (_onlyPresent) {
        final st = ctrl.attendanceOf(s.id).status;
        if (st == 'A' || st == 'E') return false;
      }
      if (_noRepeat && _doneIds.contains(s.id)) return false;
      return true;
    }).toList();
  }

  void _spin() {
    if (_anim.isAnimating) return;
    final pool = _availablePool();
    if (pool.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_noRepeat && _doneIds.isNotEmpty
              ? 'Ronda completa. Reinicia para volver a girar.'
              : 'No hay estudiantes disponibles.'),
        ),
      );
      return;
    }

    final rng = Random();
    final winnerIdx = rng.nextInt(pool.length);
    final step = 2 * pi / pool.length;
    final jitter = (rng.nextDouble() - 0.5) * step * 0.6;
    final targetCenter = (winnerIdx + 0.5) * step + jitter;
    final desiredMod = (2 * pi - (targetCenter % (2 * pi))) % (2 * pi);
    final baseTurns = (5 + rng.nextInt(3)) * 2 * pi;
    final start = _currentAngle;
    final startMod = start % (2 * pi);
    final delta = (desiredMod - startMod + 2 * pi) % (2 * pi);
    final end = start + baseTurns + delta;

    setState(() {
      _wheelPool = pool;
      _winner = null;
      _savedInfo = null;
    });

    _rotAnim = Tween<double>(begin: start, end: end).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic),
    );
    _anim.forward(from: 0).then((_) {
      if (!mounted) return;
      final picked = pool[winnerIdx];
      setState(() {
        _winner = picked;
        _doneIds.add(picked.id);
      });
    });
  }

  void _gradeWinner(double note) {
    final w = _winner;
    final course = ctrl.currentCourse;
    if (w == null || course == null) return;
    Activity? target;
    String label;
    if (_gradeTarget == 'act' && ctrl.selectedActId != null) {
      final found = ctrl.yearData.activities
          .where((a) => a.id == ctrl.selectedActId && a.courseId == course.id);
      target = found.isEmpty ? null : found.first;
      label = target != null ? '«${target.name}»' : '';
    } else {
      target = ctrl.ensureTodayParticipationActivity();
      label = '«Participación» (hoy)';
    }
    if (target == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay actividad seleccionada; usa «Participación».'),
        ),
      );
      return;
    }
    ctrl.setGrade(target.id, w.id, note);
    setState(() {
      _savedInfo =
          'Nota ${GradeCalculator.formatNote(note)} guardada para ${w.shortName} en $label';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final course = ctrl.currentCourse;
        final pool = _wheelPool.isNotEmpty && _anim.isAnimating
            ? _wheelPool
            : _availablePool();
        final displayPool = pool.isNotEmpty ? pool : ctrl.currentStudents;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Ruleta · ${course?.name ?? ""}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              TextButton(
                onPressed: _doneIds.isEmpty
                    ? null
                    : () => setState(() {
                          _doneIds.clear();
                          _winner = null;
                          _savedInfo = null;
                        }),
                child: const Text('Reiniciar ronda'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    label: const Text('Solo presentes hoy'),
                    selected: _onlyPresent,
                    onSelected: (v) => setState(() => _onlyPresent = v),
                  ),
                  FilterChip(
                    label: Text('Sin repetir (${_doneIds.length} listos)'),
                    selected: _noRepeat,
                    onSelected: (v) => setState(() => _noRepeat = v),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: SizedBox(
                  width: 280,
                  height: 296,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 16,
                        child: Transform.rotate(
                          angle: _currentAngle,
                          child: CustomPaint(
                            size: const Size(268, 268),
                            painter: _WheelPainter(
                              students: displayPool,
                              borderColor: cs.surface,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 2,
                        child: Icon(
                          Icons.arrow_drop_down,
                          size: 42,
                          color: cs.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _anim.isAnimating ? null : _spin,
                icon: const Icon(Icons.casino),
                label: Text(_anim.isAnimating ? 'Girando…' : 'Girar ruleta'),
              ),
              if (_winner != null) ...[
                const SizedBox(height: 14),
                Card(
                  color: cs.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Seleccionado',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        Text(
                          ctrl.displayName(_winner!),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                                value: 'part', label: Text('Participación hoy')),
                            ButtonSegment(
                                value: 'act', label: Text('Actividad activa')),
                          ],
                          selected: {_gradeTarget},
                          onSelectionChanged: (s) =>
                              setState(() => _gradeTarget = s.first),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [5.0, 4.5, 4.0, 3.5, 3.0, 2.0, 1.0].map((n) {
                            return FilledButton.tonal(
                              onPressed: () => _gradeWinner(n),
                              child: Text(GradeCalculator.formatNote(n)),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Otra nota (1,0–5,0)',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () {
                                final n =
                                    GradeCalculator.parseNote(_customCtrl.text);
                                if (n != null) _gradeWinner(n);
                              },
                              child: const Text('Guardar'),
                            ),
                          ],
                        ),
                        if (_savedInfo != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _savedInfo!,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<Student> students;
  final Color borderColor;

  _WheelPainter({required this.students, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    if (students.isEmpty) {
      canvas.drawCircle(center, radius, Paint()..color = Colors.grey.shade400);
      return;
    }

    final n = students.length;
    final sweep = 2 * pi / n;
    final stroke = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (var i = 0; i < n; i++) {
      final start = -pi / 2 + i * sweep;
      final hue = ((i * 36) + (i.isOdd ? 18 : 0)) % 360;
      final fill = Paint()
        ..color = HSLColor.fromAHSL(1, hue.toDouble(), 0.56, 0.38).toColor();
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        true,
        fill,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        true,
        stroke,
      );

      if (n <= 24) {
        final mid = start + sweep / 2;
        final label = students[i].shortName;
        final tp = TextPainter(
          text: TextSpan(
            text: label.length > 11 ? '${label.substring(0, 10)}…' : label,
            style: TextStyle(
              color: Colors.white,
              fontSize: n <= 8 ? 12 : (n <= 14 ? 10 : 8),
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(mid);
        tp.paint(canvas, Offset(radius * 0.36, -tp.height / 2));
        canvas.restore();
      }
    }

    canvas.drawCircle(center, 16, Paint()..color = borderColor);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) =>
      oldDelegate.students != students || oldDelegate.borderColor != borderColor;
}
