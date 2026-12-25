import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

class GradesScreen extends StatelessWidget {
  final AppController ctrl;

  const GradesScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final course = ctrl.currentCourse;
    if (course == null) {
      return const Center(child: Text('Primero crea o importa un curso.'));
    }

    final cats = ctrl.currentCategories;
    final acts = ctrl.selectedCatId != null
        ? GradeCalculator.activitiesFor(
            ctrl.yearData,
            course.id,
            ctrl.period,
            catId: ctrl.selectedCatId,
          )
        : const <Activity>[];
    final currentAct = acts.isEmpty
        ? null
        : acts.firstWhere(
            (a) => a.id == ctrl.selectedActId,
            orElse: () => acts.first,
          );
    final students = ctrl.currentStudents;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Selector de periodo
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(ctrl.state.settings.nper, (i) {
              final p = i + 1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('Periodo $p'),
                  selected: ctrl.period == p,
                  onSelected: (_) => ctrl.selectPeriod(p),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 8),
        // Categorías con porcentaje
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: cats.map((cat) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text('${cat.name} (${cat.pct}%)'),
                  selected: ctrl.selectedCatId == cat.id,
                  onSelected: (_) => ctrl.selectCategory(cat.id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        // Selector de actividad + botones
        Row(
          children: [
            Expanded(
              child: acts.isEmpty
                  ? const Text('Sin actividades en esta categoría')
                  : DropdownButtonFormField<String>(
                      value: currentAct?.id,
                      decoration: const InputDecoration(
                        labelText: 'Actividad',
                        isDense: true,
                      ),
                      items: acts
                          .map((a) => DropdownMenuItem(
                                value: a.id,
                                child: Text(a.name, overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) ctrl.selectActivity(v);
                      },
                    ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: () => _showNewActivityDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Nueva'),
            ),
          ],
        ),
        if (currentAct != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showBulkGradeDialog(context, currentAct),
                  icon: const Icon(Icons.done_all),
                  label: const Text('Misma nota'),
                ),
              ),
              const SizedBox(width: 8),
              Chip(
                label: Text(
                  'Prom. grupo: ${GradeCalculator.formatNote(GradeCalculator.courseAverage(ctrl.yearData, course.id, ctrl.period))}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (students.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Este curso aún no tiene estudiantes.'),
            ),
          )
        else
          ...students.map((s) {
            final note = currentAct != null
                ? ctrl.yearData.grades['${currentAct.id}|${s.id}']
                : null;
            final def = GradeCalculator.finalGrade(
              ctrl.yearData,
              s.id,
              course.id,
              ctrl.period,
            );
            final isRisk = def != null && def < ctrl.state.settings.pass;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  s.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Definitiva P${ctrl.period}: ${GradeCalculator.formatNote(def)}',
                  style: TextStyle(
                    color: isRisk ? cs.error : cs.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: currentAct == null
                    ? null
                    : InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _showGradeSheet(context, currentAct, s, note),
                        child: Container(
                          width: 64,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: note == null
                                ? cs.surfaceContainerHighest
                                : (note < ctrl.state.settings.pass
                                    ? cs.errorContainer
                                    : cs.primaryContainer),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            GradeCalculator.formatNote(note),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: note == null
                                  ? cs.onSurfaceVariant
                                  : (note < ctrl.state.settings.pass
                                      ? cs.onErrorContainer
                                      : cs.onPrimaryContainer),
                            ),
                          ),
                        ),
                      ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showGradeSheet(
    BuildContext context,
    Activity act,
    Student s,
    double? current,
  ) async {
    final textCtrl = TextEditingController(
      text: current != null ? GradeCalculator.formatNote(current) : '',
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(act.name, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [5.0, 4.5, 4.0, 3.5, 3.0, 2.5, 2.0, 1.0].map((n) {
                return FilledButton.tonal(
                  onPressed: () {
                    ctrl.setGrade(act.id, s.id, n);
                    Navigator.pop(ctx);
                  },
                  child: Text(GradeCalculator.formatNote(n)),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: textCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Otra nota (1,0 a 5,0)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final parsed = GradeCalculator.parseNote(textCtrl.text);
                    if (textCtrl.text.trim().isEmpty) {
                      ctrl.setGrade(act.id, s.id, null);
                      Navigator.pop(ctx);
                    } else if (parsed != null) {
                      ctrl.setGrade(act.id, s.id, parsed);
                      Navigator.pop(ctx);
                    }
                  },
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showNewActivityDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva actividad'),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            hintText: 'Ej.: Taller de laboratorio 3',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) {
                ctrl.addActivity(nameCtrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  Future<void> _showBulkGradeDialog(BuildContext context, Activity act) async {
    final noteCtrl = TextEditingController(text: '5,0');
    var onlyEmpty = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Misma nota · ${act.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noteCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Nota (1,0 a 5,0)'),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: onlyEmpty,
                title: const Text('Solo a quienes no tienen nota'),
                onChanged: (v) => setState(() => onlyEmpty = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final n = GradeCalculator.parseNote(noteCtrl.text);
                if (n != null) {
                  final applied =
                      ctrl.applyGradeToAll(act.id, n, onlyEmpty: onlyEmpty);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Nota aplicada a $applied estudiante(s)')),
                  );
                }
              },
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
  }
}
