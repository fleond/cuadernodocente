import 'package:flutter/material.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

class AttendanceScreen extends StatelessWidget {
  final AppController ctrl;

  const AttendanceScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final course = ctrl.currentCourse;
    if (course == null) {
      return const Center(child: Text('Primero crea o importa un curso.'));
    }
    final students = ctrl.currentStudents;
    final sum = GradeCalculator.attendanceForDate(
      ctrl.yearData,
      course.id,
      ctrl.selectedDate,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickDate(context),
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text('Fecha: ${ctrl.selectedDate}'),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: ctrl.markAllPresent,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Todos P'),
            ),
          ],
        ),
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
                          s.name,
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
                ],
              ),
            ),
          );
        }),
      ],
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
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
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
              color: active ? color : Theme.of(context).colorScheme.outlineVariant,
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
