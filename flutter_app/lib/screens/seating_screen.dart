import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

enum SeatTool { move, att, part, grp }

class SeatingScreen extends StatefulWidget {
  final AppController ctrl;

  const SeatingScreen({super.key, required this.ctrl});

  @override
  State<SeatingScreen> createState() => _SeatingScreenState();
}

class _SeatingScreenState extends State<SeatingScreen> {
  SeatTool _tool = SeatTool.move;
  bool _flipped = false;
  bool _quickPA = false;
  int? _selectedSlot;
  String? _selectedGroupStudent;
  String _grpMode = 'size';
  int _grpN = 4;
  String _grpStrat = 'bal';
  bool _onlyPresent = true;

  AppController get ctrl => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final course = ctrl.currentCourse;
    if (course == null) {
      return const Center(child: Text('Primero crea o importa un curso.'));
    }
    final layout = ctrl.salonLayout();
    final cols = ctrl.state.settings.salonCols;
    final rows = layout.isEmpty ? 1 : (layout.length / cols).ceil();
    final studentsById = {for (final s in ctrl.currentStudents) s.id: s};
    final groups = ctrl.currentGroups;
    final teamOf = <String, int>{};
    if (groups != null) {
      for (var ti = 0; ti < groups.teams.length; ti++) {
        for (final sid in groups.teams[ti]) {
          teamOf[sid] = ti;
        }
      }
    }
    final partAct = ctrl.findTodayParticipationActivity();

    final orderedSlots = <int>[];
    for (var vr = 0; vr < rows; vr++) {
      final rr = _flipped ? (rows - 1 - vr) : vr;
      for (var vc = 0; vc < cols; vc++) {
        final cc = _flipped ? (cols - 1 - vc) : vc;
        final idx = rr * cols + cc;
        if (idx < layout.length) orderedSlots.add(idx);
      }
    }

    Widget boardBanner = Container(
      height: 34,
      margin: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.inverseSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        _flipped
            ? 'TABLERO · TU UBICACIÓN (VISTA DOCENTE)'
            : 'TABLERO · FRENTE DEL SALÓN',
        style: TextStyle(
          color: cs.onInverseSurface,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SegmentedButton<SeatTool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: SeatTool.move, label: Text('Mover')),
            ButtonSegment(value: SeatTool.att, label: Text('Asist.')),
            ButtonSegment(value: SeatTool.part, label: Text('Partic.')),
            ButtonSegment(value: SeatTool.grp, label: Text('Grupos')),
          ],
          selected: {_tool},
          onSelectionChanged: (s) {
            setState(() {
              _tool = s.first;
              _selectedSlot = null;
              _selectedGroupStudent = null;
            });
          },
        ),
        const SizedBox(height: 10),
        _buildTopBar(context, groups),
        Row(
          children: [
            Expanded(
              child: FilterChip(
                label: Text(_flipped ? 'Vista docente ✓' : 'Invertir vista'),
                selected: _flipped,
                onSelected: (v) => setState(() => _flipped = v),
              ),
            ),
            if (_tool == SeatTool.move) ...[
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: () => ctrl.setSalonCols(-1),
                icon: const Icon(Icons.remove),
                tooltip: 'Menos columnas',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$cols col.',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => ctrl.setSalonCols(1),
                icon: const Icon(Icons.add),
                tooltip: 'Más columnas',
              ),
            ],
          ],
        ),
        if (!_flipped) boardBanner,
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.25,
          ),
          itemCount: orderedSlots.length,
          itemBuilder: (ctx, pos) {
            final idx = orderedSlots[pos];
            final sid = layout[idx];
            final stu = sid != null ? studentsById[sid] : null;
            return _buildSeatTile(
              context,
              idx: idx,
              student: stu,
              teamIdx: sid != null ? teamOf[sid] : null,
              partAct: partAct,
            );
          },
        ),
        if (_flipped) boardBanner,
        const SizedBox(height: 10),
        if (_tool == SeatTool.move)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () {
                  ctrl.reorderSeats('az');
                  setState(() => _selectedSlot = null);
                },
                child: const Text('A–Z'),
              ),
              OutlinedButton(
                onPressed: () {
                  ctrl.reorderSeats('shuffle');
                  setState(() => _selectedSlot = null);
                },
                child: const Text('Mezclar'),
              ),
              OutlinedButton(
                onPressed: () {
                  ctrl.reorderSeats('pref');
                  setState(() => _selectedSlot = null);
                },
                child: const Text('Preferenciales al frente'),
              ),
            ],
          ),
        if (_tool == SeatTool.grp && groups != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () {
                  ctrl.applyTeamsToLayout();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Equipos aplicados al plano')),
                  );
                },
                icon: const Icon(Icons.grid_view_rounded, size: 18),
                label: const Text('Aplicar al plano'),
              ),
              FilledButton.icon(
                onPressed: () => _showTeamGradeDialog(context, groups),
                icon: const Icon(Icons.grade_outlined, size: 18),
                label: const Text('Nota por equipo'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(groups.teams.length, (ti) {
            final team = groups.teams[ti];
            final col = AppTheme.teamColors[ti % AppTheme.teamColors.length];
            final grades = team
                .map((id) => GradeCalculator.finalGrade(
                      ctrl.yearData,
                      id,
                      course.id,
                      ctrl.period,
                    ))
                .whereType<double>()
                .toList();
            final avg = grades.isEmpty
                ? null
                : grades.reduce((a, b) => a + b) / grades.length;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: col, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Equipo ${ti + 1} (${team.length})',
                          style: TextStyle(
                            color: col,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Prom. P${ctrl.period}: ${GradeCalculator.formatNote(avg)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: team.map((id) {
                        final st = studentsById[id];
                        final selected = _selectedGroupStudent == id;
                        return ChoiceChip(
                          label: Text(st?.shortName ?? id),
                          selected: selected,
                          onSelected: (_) => _onGroupTap(id),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildTopBar(BuildContext context, CourseGroups? groups) {
    final course = ctrl.currentCourse!;
    switch (_tool) {
      case SeatTool.move:
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            _selectedSlot == null
                ? 'Toca un puesto y luego otro para intercambiar. Ámbar = preferencial.'
                : 'Puesto seleccionado. Toca otro puesto para intercambiar.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        );
      case SeatTool.att:
        final sum = GradeCalculator.attendanceForDate(
          ctrl.yearData,
          course.id,
          ctrl.selectedDate,
        );
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Fecha: ${ctrl.selectedDate} · P:${sum.present} A:${sum.absent} R:${sum.late} E:${sum.skipped}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: ctrl.markAllPresent,
                      child: const Text('Todos P'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Ciclar P·A·R·E'),
                      selected: !_quickPA,
                      onSelected: (_) => setState(() => _quickPA = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Rápido P / A'),
                      selected: _quickPA,
                      onSelected: (_) => setState(() => _quickPA = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      case SeatTool.part:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              'Toca cualquier estudiante en el plano para calificar «Participación» de hoy en 1 toque, cambiar asistencia o anotar en el Observador.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        );
      case SeatTool.grp:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Por tamaño'),
                      selected: _grpMode == 'size',
                      onSelected: (_) => setState(() => _grpMode = 'size'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('N° equipos'),
                      selected: _grpMode == 'count',
                      onSelected: (_) => setState(() => _grpMode = 'count'),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () =>
                          setState(() => _grpN = (_grpN - 1).clamp(2, 12)),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('$_grpN', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      onPressed: () =>
                          setState(() => _grpN = (_grpN + 1).clamp(2, 12)),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Aleatorios'),
                      selected: _grpStrat == 'rand',
                      onSelected: (_) => setState(() => _grpStrat = 'rand'),
                    ),
                    ChoiceChip(
                      label: const Text('Equilibrados'),
                      selected: _grpStrat == 'bal',
                      onSelected: (_) => setState(() => _grpStrat = 'bal'),
                    ),
                    ChoiceChip(
                      label: const Text('Por puestos'),
                      selected: _grpStrat == 'near',
                      onSelected: (_) => setState(() => _grpStrat = 'near'),
                    ),
                  ],
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _onlyPresent,
                  title: const Text('Solo presentes hoy'),
                  onChanged: (v) => setState(() => _onlyPresent = v ?? true),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      ctrl.generateTeams(
                        mode: _grpMode,
                        value: _grpN,
                        strategy: _grpStrat,
                        onlyPresentToday: _onlyPresent,
                      );
                      setState(() => _selectedGroupStudent = null);
                    },
                    child: const Text('Formar grupos'),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildSeatTile(
    BuildContext context, {
    required int idx,
    required Student? student,
    required int? teamIdx,
    required Activity? partAct,
  }) {
    final cs = Theme.of(context).colorScheme;
    Color bg = cs.surface;
    Color border = cs.outlineVariant;
    Color fg = cs.onSurface;
    String? badge;
    Color? badgeBg;

    if (student == null) {
      bg = Colors.transparent;
    } else if (_tool == SeatTool.att) {
      final entry = ctrl.attendanceOf(student.id);
      badge = entry.status ?? '·';
      if (entry.status == 'P') {
        bg = const Color(0xFF0B6B55).withValues(alpha: 0.16);
        border = const Color(0xFF0B6B55);
      } else if (entry.status == 'A') {
        bg = const Color(0xFFA12A2A).withValues(alpha: 0.18);
        border = const Color(0xFFA12A2A);
      } else if (entry.status == 'R') {
        bg = const Color(0xFFB45309).withValues(alpha: 0.18);
        border = const Color(0xFFB45309);
      } else if (entry.status == 'E') {
        bg = cs.inverseSurface;
        border = cs.inverseSurface;
        fg = cs.onInverseSurface;
      }
      if (entry.uniform) badge = '$badge · U';
    } else if (_tool == SeatTool.part) {
      final g = partAct != null
          ? ctrl.yearData.grades['${partAct.id}|${student.id}']
          : null;
      badge = GradeCalculator.formatNote(g);
      if (g != null) {
        final low = g < ctrl.state.settings.pass;
        bg = low
            ? const Color(0xFFA12A2A).withValues(alpha: 0.16)
            : const Color(0xFF0B6B55).withValues(alpha: 0.16);
        border = low ? const Color(0xFFA12A2A) : const Color(0xFF0B6B55);
      }
    } else if (_tool == SeatTool.grp && teamIdx != null) {
      final col = AppTheme.teamColors[teamIdx % AppTheme.teamColors.length];
      border = col;
      badge = 'E${teamIdx + 1}';
      badgeBg = col;
    } else if (student.pref) {
      bg = const Color(0xFFB45309).withValues(alpha: 0.16);
      border = const Color(0xFFB45309);
    }

    final isSelected = (_tool == SeatTool.move && _selectedSlot == idx) ||
        (_tool == SeatTool.grp &&
            student != null &&
            _selectedGroupStudent == student.id);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _onSeatTap(context, idx, student),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? cs.primary : border,
            width: isSelected ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              student?.shortName ?? '–',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: student == null ? cs.onSurfaceVariant : fg,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeBg ?? Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: badgeBg != null ? Colors.white : fg,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _onSeatTap(BuildContext context, int idx, Student? student) {
    if (_tool == SeatTool.move) {
      if (_selectedSlot == null) {
        setState(() => _selectedSlot = idx);
      } else if (_selectedSlot == idx) {
        setState(() => _selectedSlot = null);
      } else {
        ctrl.swapSeats(_selectedSlot!, idx);
        setState(() => _selectedSlot = null);
      }
      return;
    }
    if (student == null) return;
    if (_tool == SeatTool.att) {
      ctrl.cycleAttendance(student.id, quickPA: _quickPA);
    } else if (_tool == SeatTool.part) {
      _showQuickStudentSheet(context, student);
    } else if (_tool == SeatTool.grp) {
      _onGroupTap(student.id);
    }
  }

  void _onGroupTap(String studentId) {
    if (_selectedGroupStudent == null) {
      setState(() => _selectedGroupStudent = studentId);
    } else if (_selectedGroupStudent == studentId) {
      setState(() => _selectedGroupStudent = null);
    } else {
      ctrl.swapStudentsAcrossTeams(_selectedGroupStudent!, studentId);
      setState(() => _selectedGroupStudent = null);
    }
  }

  Future<void> _showQuickStudentSheet(BuildContext context, Student s) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: ctrl,
        builder: (ctx, _) {
          final act = ctrl.findTodayParticipationActivity();
          final g = act != null ? ctrl.yearData.grades['${act.id}|${s.id}'] : null;
          final att = ctrl.attendanceOf(s.id);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Participación de hoy · Nota actual: ${GradeCalculator.formatNote(g)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [5.0, 4.5, 4.0, 3.5, 3.0, 2.5, 2.0, 1.0].map((n) {
                    return ChoiceChip(
                      label: Text(GradeCalculator.formatNote(n)),
                      selected: g == n,
                      onSelected: (_) {
                        final target = ctrl.ensureTodayParticipationActivity();
                        if (target != null) ctrl.setGrade(target.id, s.id, n);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Asistencia de hoy',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: ['P', 'A', 'R', 'E'].map((code) {
                    return ChoiceChip(
                      label: Text(code),
                      selected: att.status == code,
                      onSelected: (_) => ctrl.setAttendanceStatus(s.id, code),
                    );
                  }).toList()
                    ..add(
                      ChoiceChip(
                        label: Text(att.uniform ? 'Sin uniforme' : 'Uniforme ✓'),
                        selected: att.uniform,
                        onSelected: (_) => ctrl.toggleUniform(s.id),
                      ),
                    ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Observador rápido (1 toque)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _obsQuickChip(ctx, s.id, 'pos', 'part', '+ Participación'),
                    _obsQuickChip(ctx, s.id, 'pos', 'ayuda', '+ Compañerismo'),
                    _obsQuickChip(ctx, s.id, 'neg', 'indisc', '! Indisciplina'),
                    _obsQuickChip(ctx, s.id, 'neg', 'cel', '! Celular'),
                    _obsQuickChip(ctx, s.id, 'neu', 'acuerdo', '· Compromiso'),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _obsQuickChip(
    BuildContext context,
    String sid,
    String type,
    String cat,
    String label,
  ) {
    return ActionChip(
      label: Text(label),
      onPressed: () {
        ctrl.addObservation(studentId: sid, type: type, cat: cat);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Anotación registrada: $label')),
        );
      },
    );
  }

  Future<void> _showTeamGradeDialog(
    BuildContext context,
    CourseGroups groups,
  ) async {
    final controllers =
        List.generate(groups.teams.length, (_) => TextEditingController());
    var skipAbsent = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nota por equipo (Participación hoy)'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...List.generate(groups.teams.length, (ti) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Equipo ${ti + 1} (${groups.teams[ti].length})',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          SizedBox(
                            width: 90,
                            child: TextField(
                              controller: controllers[ti],
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                hintText: '4,5',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: skipAbsent,
                    title: const Text('Omitir ausentes hoy'),
                    onChanged: (v) => setState(() => skipAbsent = v ?? true),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final map = <int, double>{};
                for (var i = 0; i < controllers.length; i++) {
                  final parsed = GradeCalculator.parseNote(controllers[i].text);
                  if (parsed != null) map[i] = parsed;
                }
                final applied =
                    ctrl.applyTeamGrades(map, skipAbsentToday: skipAbsent);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Notas guardadas para $applied estudiante(s)'),
                  ),
                );
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
