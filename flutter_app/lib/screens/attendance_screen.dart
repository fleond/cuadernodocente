import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/excel_export_service.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import 'holidays_screen.dart';

class AttendanceScreen extends StatefulWidget {
  final AppController ctrl;

  const AttendanceScreen({super.key, required this.ctrl});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  String _tab = 'dia'; // dia | res | mat

  AppController get ctrl => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final course = ctrl.currentCourse;
    if (course == null) {
      return const Center(child: Text('Primero crea o importa un curso.'));
    }
    final students = ctrl.currentStudents;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'dia', label: Text('Día')),
            ButtonSegment(value: 'res', label: Text('Resumen')),
            ButtonSegment(value: 'mat', label: Text('Matriz')),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            ChoiceChip(
              label: const Text('Nombre'),
              selected: ctrl.state.settings.orden != 'apellido',
              onSelected: (_) => ctrl.setOrderMode('nombre'),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('Apellido'),
              selected: ctrl.state.settings.orden == 'apellido',
              onSelected: (_) => ctrl.setOrderMode('apellido'),
            ),
            const Spacer(),
            if (_tab != 'dia') ...[
              OutlinedButton.icon(
                onPressed: () async {
                  final path = await ExcelExportService.exportCourseWorkbook(
                    state: ctrl.state,
                    course: course,
                    period: ctrl.period,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Excel (.xlsx) guardado: $path')),
                    );
                  }
                },
                icon: const Icon(Icons.table_view_outlined, size: 16),
                label: const Text('Excel'),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: () async {
                  final tsv = GradeCalculator.asistenciaTsv(
                    ctrl.yearData,
                    course.id,
                    ctrl.period,
                    ctrl.state.settings,
                  );
                  await Clipboard.setData(ClipboardData(text: tsv));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Planilla copiada: pégala en Excel o Sheets'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy_all_outlined, size: 16),
                label: const Text('Copiar'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (_tab == 'dia')
          ..._buildDayView(context, cs, course, students)
        else if (_tab == 'res')
          _buildSummaryView(context, course, students)
        else
          _buildMatrixView(context, cs, course, students),
      ],
    );
  }

  List<Widget> _buildDayView(
    BuildContext context,
    ColorScheme cs,
    Course course,
    List<Student> students,
  ) {
    final sum = GradeCalculator.attendanceForDate(
      ctrl.yearData,
      course.id,
      ctrl.selectedDate,
    );
    final holiday = ctrl.holidayForDate(ctrl.selectedDate);
    return [
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickDate(context),
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text('Fecha: ${ctrl.selectedDate}'),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: 'Festivos y días inhábiles',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => HolidaysScreen(ctrl: ctrl)),
            ),
            icon: const Icon(Icons.event_busy_outlined, size: 19),
          ),
          const SizedBox(width: 6),
          FilledButton.icon(
            onPressed: () {
              if (holiday != null) {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Día inhábil: ${holiday.name}'),
                    content: const Text(
                      'Esta fecha está marcada como día inhábil/festivo. ¿Deseas registrar asistencia de todos modos (por ejemplo, por reposición)?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () {
                          ctrl.markAllPresent();
                          Navigator.pop(ctx);
                        },
                        child: const Text('Registrar igual'),
                      ),
                    ],
                  ),
                );
              } else {
                ctrl.markAllPresent();
              }
            },
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: const Text('Todos P'),
          ),
        ],
      ),
      if (holiday != null) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: cs.tertiaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.event_busy, color: cs.onTertiaryContainer, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Día inhábil: ${holiday.name} (${holiday.kind})',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: cs.onTertiaryContainer,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => HolidaysScreen(ctrl: ctrl)),
                ),
                child: const Text('Gestionar'),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 10),
      Row(
        children: [
          _CountChip('Pres.', sum.present, const Color(0xFF0B6B55)),
          const SizedBox(width: 6),
          _CountChip('Faltas', sum.absent, const Color(0xFFA12A2A)),
          const SizedBox(width: 6),
          _CountChip('Ret.', sum.late, const Color(0xFFB45309)),
          const SizedBox(width: 6),
          _CountChip('Evas.', sum.skipped, cs.inverseSurface),
        ],
      ),
      const SizedBox(height: 12),
      ...students.map((s) {
        final entry = ctrl.attendanceOf(s.id);
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ctrl.displayName(s),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ActionChip(
                      avatar: Icon(
                        entry.uniform
                            ? Icons.warning_amber_rounded
                            : Icons.checkroom_outlined,
                        size: 16,
                      ),
                      label: Text(entry.uniform ? 'Sin uniforme' : 'Uniforme ✓'),
                      backgroundColor: entry.uniform ? cs.errorContainer : null,
                      onPressed: () => ctrl.toggleUniform(s.id),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _StatusBtn('Presente', 'P', entry.status == 'P',
                        const Color(0xFF0B6B55), () {
                      ctrl.setAttendanceStatus(s.id, 'P');
                    }),
                    const SizedBox(width: 6),
                    _StatusBtn('Ausente', 'A', entry.status == 'A',
                        const Color(0xFFA12A2A), () {
                      ctrl.setAttendanceStatus(s.id, 'A');
                    }),
                    const SizedBox(width: 6),
                    _StatusBtn('Retardo', 'R', entry.status == 'R',
                        const Color(0xFFB45309), () {
                      ctrl.setAttendanceStatus(s.id, 'R');
                    }),
                    const SizedBox(width: 6),
                    _StatusBtn('Evasión', 'E', entry.status == 'E',
                        cs.inverseSurface, () {
                      ctrl.setAttendanceStatus(s.id, 'E');
                    }),
                  ],
                ),
                if (entry.status == 'A' || entry.status == 'E') ...[
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () => _editExcuse(context, s.id, entry.excuse),
                    icon: const Icon(Icons.note_alt_outlined, size: 16),
                    label: Text(
                      (entry.excuse != null && entry.excuse!.isNotEmpty)
                          ? 'Justificación: ${entry.excuse}'
                          : 'Agregar justificación / observación',
                    ),
                  ),
                ],
                if (entry.uniform) ...[
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: () =>
                        _editUniformNote(context, s.id, entry.uniformNote),
                    icon: const Icon(Icons.checkroom_outlined, size: 16),
                    label: Text(
                      entry.uniformNote.isNotEmpty
                          ? 'Uniforme: ${entry.uniformNote}'
                          : 'Agregar observación de uniforme',
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }),
    ];
  }

  Widget _buildSummaryView(
    BuildContext context,
    Course course,
    List<Student> students,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(ctrl.state.settings.nper, (i) {
              final p = i + 1;
              return Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 10),
                child: ChoiceChip(
                  label: Text('Periodo $p'),
                  selected: ctrl.period == p,
                  onSelected: (_) => ctrl.selectPeriod(p),
                ),
              );
            }),
          ),
        ),
        ...students.map((s) {
          final st = GradeCalculator.studentAttendancePeriod(
            ctrl.yearData,
            s.id,
            course.id,
            ctrl.period,
            ctrl.state.settings,
          );
          final pct = st.recorded > 0
              ? (((st.present + st.late) / st.recorded) * 100).round()
              : null;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(
                ctrl.displayName(s),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'P:${st.present} · A:${st.absent} (J:${st.excused}) · R:${st.late} · E:${st.skipped} · Unif.:${st.uniformIssues}',
              ),
              trailing: Text(
                pct == null ? '–' : '$pct%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMatrixView(
    BuildContext context,
    ColorScheme cs,
    Course course,
    List<Student> students,
  ) {
    final dates = GradeCalculator.attendanceDatesForPeriod(
      ctrl.yearData,
      course.id,
      ctrl.period,
      ctrl.state.settings,
    );
    if (dates.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('No hay fechas registradas en el periodo ${ctrl.period}.'),
        ),
      );
    }
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 14,
          columns: [
            const DataColumn(label: Text('Estudiante')),
            ...dates.map((dt) => DataColumn(
                label: Text(dt.length >= 10 ? dt.substring(5) : dt))),
          ],
          rows: students.map((s) {
            return DataRow(cells: [
              DataCell(Text(
                ctrl.displayName(s),
                style: const TextStyle(fontWeight: FontWeight.w700),
              )),
              ...dates.map((dt) {
                final e = ctrl.yearData.att[course.id]?[dt]?[s.id];
                final code = (e == null || e.status == null)
                    ? '·'
                    : (e.status == 'A' &&
                            e.excuse != null &&
                            e.excuse!.isNotEmpty
                        ? 'J'
                        : e.status!);
                Color? col;
                if (code == 'P') col = const Color(0xFF0B6B55);
                if (code == 'A') col = const Color(0xFFA12A2A);
                if (code == 'R') col = const Color(0xFFB45309);
                if (code == 'J') col = const Color(0xFF1F4E8C);
                if (code == 'E') col = cs.inverseSurface;
                return DataCell(Text(
                  code,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: col,
                  ),
                ));
              }),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final initial = DateTime.tryParse(ctrl.selectedDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      ctrl.selectDate(GradeCalculator.todayIso(picked));
    }
  }

  Future<void> _editExcuse(
    BuildContext context,
    String studentId,
    String? current,
  ) async {
    final tc = TextEditingController(text: current ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Justificación / observación'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Ej.: incapacidad médica, cita...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.setExcuse(studentId, tc.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _editUniformNote(
    BuildContext context,
    String studentId,
    String current,
  ) async {
    final tc = TextEditingController(text: current);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Observación de uniforme'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Ej.: sin chaqueta, tenis de otro color...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.setUniformNote(studentId, tc.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _CountChip(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBtn extends StatelessWidget {
  final String label;
  final String code;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _StatusBtn(this.label, this.code, this.active, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? color
                  : Theme.of(context).colorScheme.outlineVariant,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : null,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
