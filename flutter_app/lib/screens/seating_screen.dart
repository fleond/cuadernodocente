import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../services/pdf_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/student_avatar.dart';

enum SeatTool { move, att, part, grp }

class SeatingScreen extends StatefulWidget {
  final AppController ctrl;

  const SeatingScreen({super.key, required this.ctrl});

  @override
  State<SeatingScreen> createState() => _SeatingScreenState();
}

class _SeatingScreenState extends State<SeatingScreen> {
  String _space = 'salon'; // salon | lab
  SeatTool _tool = SeatTool.move;
  bool _flipped = false;
  bool _quickPA = false;
  int? _selectedSlot;
  String? _selectedGroupStudent;
  String _grpMode = 'size'; // size | count | lab
  int _grpN = 4;
  String _grpStrat = 'bal'; // rand | bal | near
  bool _onlyPresent = true;

  AppController get ctrl => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final course = ctrl.currentCourse;
    if (course == null) {
      return const Center(child: Text('Primero crea o importa un curso.'));
    }

    final isLab = _space == 'lab';
    final lab = isLab ? ctrl.currentLab : null;
    final layout =
        (isLab && lab != null) ? ctrl.labLayout(lab) : ctrl.salonLayout();
    final cols = ctrl.state.settings.salonCols;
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

    Widget boardBanner = Container(
      height: 34,
      margin: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.inverseSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isLab
            ? (_flipped
                ? 'MESA DEL DOCENTE · TU UBICACIÓN (VISTA DOCENTE)'
                : 'MESA DEL DOCENTE · DUCHA DE SEGURIDAD')
            : (_flipped
                ? 'TABLERO · TU UBICACIÓN (VISTA DOCENTE)'
                : 'TABLERO · FRENTE DEL SALÓN'),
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
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'salon', label: Text('Salón de clases')),
            ButtonSegment(value: 'lab', label: Text('Laboratorio')),
          ],
          selected: {_space},
          onSelectionChanged: (s) => setState(() {
            _space = s.first;
            _selectedSlot = null;
            _selectedGroupStudent = null;
            if (_space == 'salon' && _grpMode == 'lab') _grpMode = 'size';
          }),
        ),
        const SizedBox(height: 8),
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
        if (isLab) _buildLabSelector(context, lab),
        _buildTopBar(context, groups, lab),
        Row(
          children: [
            Expanded(
              child: FilterChip(
                label: Text(_flipped ? 'Vista docente ✓' : 'Invertir vista'),
                selected: _flipped,
                onSelected: (v) => setState(() => _flipped = v),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  final bytes = await PdfService.buildSeatingPdf(
                    state: ctrl.state,
                    course: course,
                    layout: layout,
                    flipped: _flipped,
                    lab: isLab ? lab : null,
                  );
                  final path = await PdfService.shareOrSavePdf(
                    bytes,
                    'Plano-${course.name}-${isLab && lab != null ? lab.name : "salon"}.pdf',
                    title: 'Plano del aula · ${course.name}',
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('PDF listo: $path')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error PDF: $e')),
                    );
                  }
                }
              },
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
              label: const Text('PDF'),
            ),
            if (!isLab && _tool == SeatTool.move) ...[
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
        if (isLab && lab != null)
          _buildLabGrid(context, lab, layout, studentsById, teamOf, partAct)
        else
          _buildSalonGrid(context, cols, layout, studentsById, teamOf, partAct),
        if (_flipped) boardBanner,
        const SizedBox(height: 10),
        if (_tool == SeatTool.move)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () {
                  if (isLab && lab != null) {
                    ctrl.reorderLabSeats(lab, 'az');
                  } else {
                    ctrl.reorderSeats('az');
                  }
                  setState(() => _selectedSlot = null);
                },
                child: const Text('A–Z'),
              ),
              OutlinedButton(
                onPressed: () {
                  if (isLab && lab != null) {
                    ctrl.reorderLabSeats(lab, 'shuffle');
                  } else {
                    ctrl.reorderSeats('shuffle');
                  }
                  setState(() => _selectedSlot = null);
                },
                child: const Text('Mezclar'),
              ),
              OutlinedButton(
                onPressed: () {
                  if (isLab && lab != null) {
                    ctrl.reorderLabSeats(lab, 'pref');
                  } else {
                    ctrl.reorderSeats('pref');
                  }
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
                  ctrl.applyTeamsToLayout(lab: isLab ? lab : null);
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
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final bytes = await PdfService.buildGroupsPdf(
                      state: ctrl.state,
                      course: course,
                      groups: groups,
                      period: ctrl.period,
                    );
                    final path = await PdfService.shareOrSavePdf(
                      bytes,
                      'Equipos-${course.name}-${GradeCalculator.todayIso()}.pdf',
                      title: 'Equipos · ${course.name}',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('PDF listo: $path')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error PDF: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF equipos'),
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
                      passMark: ctrl.state.settings.pass,
                      absMin: ctrl.state.settings.absMin,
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

  Widget _buildLabSelector(BuildContext context, LabConfig? lab) {
    final cs = Theme.of(context).colorScheme;
    final cap = lab?.totalCapacity ?? 0;
    final nStu = ctrl.currentStudents.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...ctrl.state.labs.map((l) => Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 8),
                    child: ChoiceChip(
                      label: Text('${l.name} (${l.mesas} mesas)'),
                      selected: lab?.id == l.id,
                      onSelected: (_) {
                        ctrl.selectLab(l.id);
                        setState(() => _selectedSlot = null);
                      },
                    ),
                  )),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('Laboratorio'),
                  onPressed: ctrl.addLab,
                ),
              ),
            ],
          ),
        ),
        if (lab != null && _tool == SeatTool.move)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              initiallyExpanded: cap < nStu,
              title: Text(
                'Configurar ${lab.name}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                cap < nStu
                    ? 'Faltan ${nStu - cap} sillas ($cap / $nStu)'
                    : '$cap sillas para $nStu estudiantes',
                style: TextStyle(color: cap < nStu ? cs.error : cs.primary),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Número de mesas')),
                    IconButton.filledTonal(
                      onPressed: () => ctrl.changeLabTables(-1),
                      icon: const Icon(Icons.remove),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '${lab.mesas}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => ctrl.changeLabTables(1),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Sillas en todas las mesas')),
                    IconButton.filledTonal(
                      onPressed: () => ctrl.changeLabDefaultChairs(-1),
                      icon: const Icon(Icons.remove),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '${lab.puestos}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => ctrl.changeLabDefaultChairs(1),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _renameLabDialog(context, lab),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Renombrar'),
                    ),
                    const Spacer(),
                    if (ctrl.state.labs.length > 1)
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: cs.error),
                        onPressed: ctrl.deleteCurrentLab,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Eliminar'),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSalonGrid(
    BuildContext context,
    int cols,
    List<String?> layout,
    Map<String, Student> studentsById,
    Map<String, int> teamOf,
    Activity? partAct,
  ) {
    final rows = layout.isEmpty ? 1 : (layout.length / cols).ceil();
    final orderedSlots = <int>[];
    for (var vr = 0; vr < rows; vr++) {
      final rr = _flipped ? (rows - 1 - vr) : vr;
      for (var vc = 0; vc < cols; vc++) {
        final cc = _flipped ? (cols - 1 - vc) : vc;
        final idx = rr * cols + cc;
        if (idx < layout.length) orderedSlots.add(idx);
      }
    }
    return GridView.builder(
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
          lab: null,
        );
      },
    );
  }

  Widget _buildLabGrid(
    BuildContext context,
    LabConfig lab,
    List<String?> layout,
    Map<String, Student> studentsById,
    Map<String, int> teamOf,
    Activity? partAct,
  ) {
    final cs = Theme.of(context).colorScheme;
    final mOrder = List.generate(
      lab.mesas,
      (i) => _flipped ? (lab.mesas - 1 - i) : i,
    );
    final wide = MediaQuery.of(context).size.width > 640;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: wide ? 2 : 1,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 172,
      ),
      itemCount: mOrder.length,
      itemBuilder: (ctx, pos) {
        final m = mOrder[pos];
        final n = lab.sillas[m];
        final tableCols = n > 4 ? (n / 2).ceil() : n;
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'Mesa ${m + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                    ),
                  ),
                  const Spacer(),
                  if (_tool == SeatTool.move) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ctrl.changeLabTableChairs(m, -1),
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                    ),
                    Text('$n', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ctrl.changeLabTableChairs(m, 1),
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                    ),
                  ] else
                    Text(
                      '$n sillas',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: tableCols,
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                    childAspectRatio: 1.5,
                  ),
                  itemCount: n,
                  itemBuilder: (ctx, p) {
                    final vp = _flipped ? (n - 1 - p) : p;
                    final idx = m * LabConfig.stride + vp;
                    final sid = idx < layout.length ? layout[idx] : null;
                    final stu = sid != null ? studentsById[sid] : null;
                    return _buildSeatTile(
                      context,
                      idx: idx,
                      student: stu,
                      teamIdx: sid != null ? teamOf[sid] : null,
                      partAct: partAct,
                      lab: lab,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar(BuildContext context, CourseGroups? groups, LabConfig? lab) {
    final course = ctrl.currentCourse!;
    final isLab = _space == 'lab';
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
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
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
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('Por tamaño'),
                      selected: _grpMode == 'size',
                      onSelected: (_) => setState(() => _grpMode = 'size'),
                    ),
                    ChoiceChip(
                      label: const Text('N° equipos'),
                      selected: _grpMode == 'count',
                      onSelected: (_) => setState(() => _grpMode = 'count'),
                    ),
                    if (isLab)
                      ChoiceChip(
                        label: const Text('Por mesas'),
                        selected: _grpMode == 'lab',
                        onSelected: (_) => setState(() => _grpMode = 'lab'),
                      ),
                  ],
                ),
                if (_grpMode != 'lab') ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _grpMode == 'count'
                              ? 'Cantidad de equipos'
                              : 'Integrantes máx. por equipo',
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _grpN = (_grpN - 1).clamp(2, 12)),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('$_grpN',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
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
                ],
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
                        lab: isLab ? lab : null,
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
    required LabConfig? lab,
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
      borderRadius: BorderRadius.circular(10),
      onTap: () => _onSeatTap(context, idx, student, lab),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? cs.primary : border,
            width: isSelected ? 2.5 : 1.4,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (student != null && student.photoFile.isNotEmpty) ...[
              StudentAvatar(student: student, radius: 10),
              const SizedBox(height: 1),
            ],
            Text(
              student?.shortName ?? '–',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: student == null ? cs.onSurfaceVariant : fg,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeBg ?? Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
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

  void _onSeatTap(
    BuildContext context,
    int idx,
    Student? student,
    LabConfig? lab,
  ) {
    if (_tool == SeatTool.move) {
      if (_selectedSlot == null) {
        setState(() => _selectedSlot = idx);
      } else if (_selectedSlot == idx) {
        setState(() => _selectedSlot = null);
      } else {
        if (lab != null) {
          ctrl.swapLabSeats(lab, _selectedSlot!, idx);
        } else {
          ctrl.swapSeats(_selectedSlot!, idx);
        }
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

  Future<void> _renameLabDialog(BuildContext context, LabConfig lab) async {
    final tc = TextEditingController(text: lab.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nombre del laboratorio'),
        content: TextField(controller: tc, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.renameLab(tc.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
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
                  ctrl.displayName(s),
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
