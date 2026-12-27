import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

Color parseHexColor(String hex, Color fallback) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final v = int.tryParse('FF$clean', radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

class RubricsScreen extends StatelessWidget {
  final AppController ctrl;

  const RubricsScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final rubrics = ctrl.state.rubrics;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Rúbricas y listas de cotejo',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Nueva rúbrica'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              Card(
                color: cs.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Plantillas listas para usar',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Crea una rúbrica o lista de cotejo reutilizable y aplícala desde Notas para calcular la nota automáticamente.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () {
                              ctrl.addRubric(Rubric.sampleRubric());
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Plantilla de rúbrica creada'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.grid_view_outlined, size: 18),
                            label: const Text('+ Rúbrica exposición'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              ctrl.addRubric(Rubric.sampleChecklist());
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Lista de cotejo creada'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.checklist_rtl, size: 18),
                            label: const Text('+ Cotejo laboratorio'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (rubrics.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Aún no tienes rúbricas ni listas de cotejo. Usa una plantilla de arriba o pulsa «Nueva rúbrica».',
                    ),
                  ),
                )
              else
                ...rubrics.map((r) {
                  final totalW = r.criteria.fold<int>(0, (a, c) => a + c.weight);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.name,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  r.kind == 'cotejo' ? 'Cotejo' : 'Rúbrica',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ...r.criteria.map((c) {
                            final pct = totalW > 0
                                ? ((c.weight * 100) / totalW).round()
                                : 0;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '• ${c.name} ($pct%) — ${c.levels.map((l) => "${l.label}: ${GradeCalculator.formatNote(l.points)}").join(" · ")}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    _openEditor(context, existing: r),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Editar'),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: cs.error,
                                ),
                                onPressed: () => _confirmDelete(context, r),
                                icon:
                                    const Icon(Icons.delete_outline, size: 18),
                                label: const Text('Eliminar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, Rubric r) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar rúbrica?'),
        content: Text(
          'Se eliminará «${r.name}» del banco. Las notas ya guardadas en el cuaderno se conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.deleteRubric(r.id);
              Navigator.pop(ctx);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, {Rubric? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var kind = existing?.kind ?? 'rubrica';
    final criteria = existing != null
        ? existing.criteria
            .map((c) => RubricCriterion(
                  id: c.id,
                  name: c.name,
                  weight: c.weight,
                  levels: List<RubricLevel>.from(c.levels),
                ))
            .toList()
        : [
            RubricCriterion(
              id: genUid(),
              name: 'Criterio 1',
              weight: 50,
              levels: Rubric.defaultRubricLevels(),
            ),
            RubricCriterion(
              id: genUid(),
              name: 'Criterio 2',
              weight: 50,
              levels: Rubric.defaultRubricLevels(),
            ),
          ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nueva rúbrica / cotejo' : 'Editar'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nombre',
                      hintText: 'Ej. Rúbrica de informe de laboratorio',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'rubrica', label: Text('Rúbrica')),
                      ButtonSegment(
                          value: 'cotejo', label: Text('Lista de cotejo')),
                    ],
                    selected: {kind},
                    onSelectionChanged: (s) {
                      setState(() {
                        kind = s.first;
                        final defLvls = kind == 'cotejo'
                            ? Rubric.defaultChecklistLevels()
                            : Rubric.defaultRubricLevels();
                        for (var i = 0; i < criteria.length; i++) {
                          criteria[i] = criteria[i].copyWith(levels: defLvls);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Criterios y peso relativo',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  ...List.generate(criteria.length, (i) {
                    final c = criteria[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    initialValue: c.name,
                                    decoration: InputDecoration(
                                      labelText: 'Criterio ${i + 1}',
                                      isDense: true,
                                    ),
                                    onChanged: (v) => criteria[i] =
                                        criteria[i].copyWith(name: v),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 68,
                                  child: TextFormField(
                                    initialValue: '${c.weight}',
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Peso',
                                      isDense: true,
                                    ),
                                    onChanged: (v) {
                                      final w = int.tryParse(v.trim());
                                      if (w != null && w > 0) {
                                        criteria[i] =
                                            criteria[i].copyWith(weight: w);
                                      }
                                    },
                                  ),
                                ),
                                if (criteria.length > 1)
                                  IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () =>
                                        setState(() => criteria.removeAt(i)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: List.generate(c.levels.length, (li) {
                                final lv = c.levels[li];
                                return ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    '${lv.label}: ${GradeCalculator.formatNote(lv.points)}',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  onPressed: () async {
                                    final ptCtrl = TextEditingController(
                                      text: GradeCalculator.formatNote(lv.points),
                                    );
                                    final lblCtrl =
                                        TextEditingController(text: lv.label);
                                    final ok = await showDialog<bool>(
                                      context: ctx,
                                      builder: (dctx) => AlertDialog(
                                        title: const Text('Editar nivel'),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            TextField(
                                              controller: lblCtrl,
                                              decoration: const InputDecoration(
                                                labelText: 'Etiqueta',
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: ptCtrl,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                  decimal: true),
                                              decoration: const InputDecoration(
                                                labelText: 'Puntaje / nota',
                                              ),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dctx, false),
                                            child: const Text('Cancelar'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(dctx, true),
                                            child: const Text('Aplicar'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (ok == true) {
                                      final p = ctrl.parseGrade(ptCtrl.text);
                                      if (p != null) {
                                        final nextLvls =
                                            List<RubricLevel>.from(c.levels);
                                        nextLvls[li] = lv.copyWith(
                                          label: lblCtrl.text.trim().isEmpty
                                              ? lv.label
                                              : lblCtrl.text.trim(),
                                          points: p,
                                        );
                                        setState(() {
                                          criteria[i] = criteria[i]
                                              .copyWith(levels: nextLvls);
                                        });
                                      }
                                    }
                                  },
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        criteria.add(RubricCriterion(
                          id: genUid(),
                          name: 'Criterio ${criteria.length + 1}',
                          weight: 25,
                          levels: kind == 'cotejo'
                              ? Rubric.defaultChecklistLevels()
                              : Rubric.defaultRubricLevels(),
                        ));
                      });
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Añadir criterio'),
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
                final title = nameCtrl.text.trim();
                if (title.isEmpty || criteria.isEmpty) return;
                final r = Rubric(
                  id: existing?.id ?? genUid(),
                  name: title,
                  kind: kind,
                  criteria: criteria,
                  created: existing?.created ??
                      DateTime.now().millisecondsSinceEpoch,
                );
                if (existing == null) {
                  ctrl.addRubric(r);
                } else {
                  ctrl.updateRubric(r);
                }
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja modal interactiva para evaluar a un estudiante (o secuencialmente al grupo)
/// con una rúbrica o lista de cotejo y guardar la nota resultante en Notas.
Future<void> showRubricEvalSheet({
  required BuildContext context,
  required AppController ctrl,
  required Activity activity,
  required List<Student> students,
  int initialIndex = 0,
}) async {
  if (students.isEmpty) return;
  if (ctrl.state.rubrics.isEmpty) {
    ctrl.addRubric(Rubric.sampleRubric());
  }

  var idx = initialIndex.clamp(0, students.length - 1);
  String rubricId = activity.rubricId.isNotEmpty &&
          ctrl.rubricById(activity.rubricId) != null
      ? activity.rubricId
      : ctrl.state.rubrics.first.id;

  Map<String, String> loadSelections(String sid, String rid) {
    final existing = ctrl.rubricEvalFor(activity.id, sid);
    if (existing != null && existing.rubricId == rid) {
      return Map<String, String>.from(existing.selections);
    }
    return {};
  }

  var selections = loadSelections(students[idx].id, rubricId);
  final noteCtrl = TextEditingController(
    text: ctrl.rubricEvalFor(activity.id, students[idx].id)?.note ?? '',
  );

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final cs = Theme.of(ctx).colorScheme;
        final stu = students[idx];
        final rubric =
            ctrl.rubricById(rubricId) ?? ctrl.state.rubrics.first;
        final scale = ctrl.state.settings.scale;
        final liveScore = GradeCalculator.scoreRubric(
          rubric,
          selections,
          minGrade: scale.minGrade,
          maxGrade: scale.maxGrade,
        );
        final lvl = GradeCalculator.levelForGrade(liveScore, scale);

        void switchStudent(int nextIdx) {
          idx = nextIdx.clamp(0, students.length - 1);
          selections = loadSelections(students[idx].id, rubric.id);
          noteCtrl.text =
              ctrl.rubricEvalFor(activity.id, students[idx].id)?.note ?? '';
          setState(() {});
        }

        void saveCurrent({bool advance = false}) {
          if (liveScore == null) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(
                content: Text('Selecciona al menos un criterio para calificar'),
              ),
            );
            return;
          }
          ctrl.linkActivityRubric(activity.id, rubric.id);
          ctrl.saveRubricEval(
            activity.id,
            stu.id,
            RubricEval(
              rubricId: rubric.id,
              selections: Map<String, String>.from(selections),
              note: noteCtrl.text.trim(),
              score: liveScore,
              ts: DateTime.now().millisecondsSinceEpoch,
            ),
          );
          if (advance && idx < students.length - 1) {
            switchStudent(idx + 1);
          } else {
            Navigator.pop(ctx);
          }
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.82,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: idx > 0 ? () => switchStudent(idx - 1) : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            ctrl.displayName(stu),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${activity.name} · ${idx + 1}/${students.length}',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: idx < students.length - 1
                          ? () => switchStudent(idx + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: rubric.id,
                  decoration: const InputDecoration(
                    labelText: 'Rúbrica / Lista de cotejo',
                    isDense: true,
                  ),
                  items: ctrl.state.rubrics
                      .map((r) => DropdownMenuItem(
                            value: r.id,
                            child: Text(r.name),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        rubricId = v;
                        selections = loadSelections(stu.id, v);
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'Nota calculada: ${GradeCalculator.formatNote(liveScore)}',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                      const Spacer(),
                      if (lvl != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: parseHexColor(lvl.colorHex, cs.primary),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            lvl.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    children: [
                      ...rubric.criteria.map((c) {
                        final selected = selections[c.id];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c.name} (peso ${c.weight})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: c.levels.map((lv) {
                                    return ChoiceChip(
                                      label: Text(
                                        '${lv.label} (${GradeCalculator.formatNote(lv.points)})',
                                      ),
                                      selected: selected == lv.id,
                                      onSelected: (_) => setState(
                                        () => selections[c.id] = lv.id,
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 6),
                      TextField(
                        controller: noteCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Retroalimentación opcional',
                          hintText: 'Fortalezas o sugerencias para el estudiante...',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (liveScore != null)
                      IconButton.outlined(
                        tooltip: 'Copiar retroalimentación',
                        onPressed: () async {
                          final txt = GradeCalculator.formatRubricFeedback(
                            rubric,
                            RubricEval(
                              rubricId: rubric.id,
                              selections: selections,
                              note: noteCtrl.text.trim(),
                              score: liveScore,
                            ),
                            studentName: ctrl.displayName(stu),
                            activityName: activity.name,
                            scale: scale,
                          );
                          await Clipboard.setData(ClipboardData(text: txt));
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Retroalimentación copiada'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_outlined),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => saveCurrent(advance: false),
                        child: const Text('Guardar'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => saveCurrent(advance: true),
                        child: Text(
                          idx < students.length - 1
                              ? 'Guardar y sig. →'
                              : 'Finalizar',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  noteCtrl.dispose();
}
