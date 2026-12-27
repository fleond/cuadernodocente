import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import 'categories_screen.dart';
import 'recoveries_screen.dart';
import 'rubrics_screen.dart';

class GradesScreen extends StatefulWidget {
  final AppController ctrl;

  const GradesScreen({super.key, required this.ctrl});

  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  bool _summaryMode = false;

  AppController get ctrl => widget.ctrl;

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
    final avg = GradeCalculator.courseAverage(
      ctrl.yearData,
      course.id,
      ctrl.period,
      passMark: ctrl.state.settings.pass,
      absMin: ctrl.state.settings.absMin,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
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
        Row(
          children: [
            Expanded(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Por categoría')),
                  ButtonSegment(value: true, label: Text('Planilla')),
                ],
                selected: {_summaryMode},
                onSelectionChanged: (s) => setState(() => _summaryMode = s.first),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Categorías y porcentajes',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => CategoriesScreen(ctrl: ctrl)),
              ),
              icon: const Icon(Icons.pie_chart_outline),
            ),
            IconButton.filledTonal(
              tooltip: 'Rúbricas y listas de cotejo',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RubricsScreen(ctrl: ctrl)),
              ),
              icon: const Icon(Icons.checklist_rtl),
            ),
            IconButton.filledTonal(
              tooltip: 'Nivelaciones y recuperaciones',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RecoveriesScreen(ctrl: ctrl)),
              ),
              icon: const Icon(Icons.trending_up),
            ),
          ],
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
            Chip(
              label: Text(
                'Prom.: ${GradeCalculator.formatNote(avg)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_summaryMode)
          _buildSummaryTable(context, course, cats, students)
        else ...[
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
                                  child: Text(
                                    '${a.name} (${a.date})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) ctrl.selectActivity(v);
                        },
                      ),
              ),
              if (currentAct != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Editar actividad',
                  onPressed: () => _showActivityDialog(context, existing: currentAct),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
              const SizedBox(width: 4),
              FilledButton.tonalIcon(
                onPressed: () => _showActivityDialog(context),
                icon: const Icon(Icons.add),
                label: const Text('Nueva'),
              ),
            ],
          ),
          if (currentAct != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _startQuickCapture(context, currentAct, students),
                  icon: const Icon(Icons.bolt, size: 18),
                  label: const Text('Captura rápida'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showBulkGradeDialog(context, currentAct),
                  icon: const Icon(Icons.done_all, size: 18),
                  label: const Text('Misma nota'),
                ),
                OutlinedButton.icon(
                  onPressed: students.isEmpty
                      ? null
                      : () => showRubricEvalSheet(
                            context: context,
                            ctrl: ctrl,
                            activity: currentAct,
                            students: students,
                          ),
                  icon: const Icon(Icons.checklist_rtl, size: 18),
                  label: const Text('Con rúbrica'),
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
              final eff = currentAct != null
                  ? GradeCalculator.effectiveGrade(
                      ctrl.yearData,
                      currentAct,
                      s.id,
                      absMin: ctrl.state.settings.absMin,
                    )
                  : const EffectiveGrade();
              final miss = currentAct != null &&
                  ctrl.yearData.grades['${currentAct.id}|${s.id}'] == null &&
                  ctrl.yearData.missing['${currentAct.id}|${s.id}'] == true;
              final defInfo = GradeCalculator.finalGradeInfo(
                ctrl.yearData,
                s.id,
                course.id,
                ctrl.period,
                passMark: ctrl.state.settings.pass,
                absMin: ctrl.state.settings.absMin,
              );
              final defLevel = GradeCalculator.levelForGrade(
                defInfo.value,
                ctrl.state.settings.scale,
              );
              final hasRubricEval = currentAct != null &&
                  ctrl.rubricEvalFor(currentAct.id, s.id) != null;
              final isRisk = defInfo.value != null &&
                  defInfo.value! < ctrl.state.settings.pass;

              String badgeText = '–';
              Color badgeBg = cs.surfaceContainerHighest;
              Color badgeFg = cs.onSurfaceVariant;
              if (eff.kind == 'ex') {
                badgeText = 'EX';
                badgeBg = cs.secondaryContainer;
                badgeFg = cs.onSecondaryContainer;
              } else if (miss) {
                badgeText = 'NE';
                badgeBg = cs.errorContainer;
                badgeFg = cs.onErrorContainer;
              } else if (eff.kind == 'min') {
                badgeText = '${GradeCalculator.formatNote(eff.value)}*';
                badgeBg = cs.errorContainer;
                badgeFg = cs.onErrorContainer;
              } else if (eff.value != null) {
                badgeText = GradeCalculator.formatNote(eff.value);
                final low = eff.value! < ctrl.state.settings.pass;
                badgeBg = low ? cs.errorContainer : cs.primaryContainer;
                badgeFg = low ? cs.onErrorContainer : cs.onPrimaryContainer;
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    ctrl.displayName(s),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Def. P${ctrl.period}: ${GradeCalculator.formatNote(defInfo.value)}${defInfo.recovered ? " (Rec.)" : ""}',
                        style: TextStyle(
                          color: isRisk ? cs.error : cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (defLevel != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: parseHexColor(defLevel.colorHex, cs.primary)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            defLevel.shortLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color:
                                  parseHexColor(defLevel.colorHex, cs.primary),
                            ),
                          ),
                        ),
                      if (hasRubricEval)
                        Text(
                          '· Rúbrica',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (eff.kind == 'ex')
                        Text(
                          '· Eximido (${GradeCalculator.exemptionLabels[eff.exemption?.reason] ?? ""})',
                          style: TextStyle(fontSize: 12, color: cs.secondary),
                        ),
                      if (eff.kind == 'min')
                        Text(
                          '· No presente',
                          style: TextStyle(fontSize: 12, color: cs.error),
                        ),
                      if (miss)
                        Text(
                          '· No entregó',
                          style: TextStyle(fontSize: 12, color: cs.error),
                        ),
                    ],
                  ),
                  trailing: currentAct == null
                      ? null
                      : InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _showGradeSheet(context, currentAct, s),
                          child: Container(
                            width: 68,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ),
                ),
              );
            }),
        ],
      ],
    );
  }

  Widget _buildSummaryTable(
    BuildContext context,
    Course course,
    List<GradeCategory> cats,
    List<Student> students,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final tsv = GradeCalculator.notasTsv(
              ctrl.yearData,
              course.id,
              ctrl.period,
              ctrl.state.settings,
            );
            await Clipboard.setData(ClipboardData(text: tsv));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Planilla copiada: pégala en Excel o Sheets'),
                ),
              );
            }
          },
          icon: const Icon(Icons.copy_all_outlined, size: 18),
          label: const Text('Copiar planilla (Excel / Sheets)'),
        ),
        const SizedBox(height: 8),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 16,
              columns: [
                const DataColumn(label: Text('Estudiante')),
                ...cats.map(
                  (c) => DataColumn(label: Text('${c.name}\n${c.pct}%')),
                ),
                DataColumn(label: Text('Def. P${ctrl.period}')),
                if (ctrl.state.settings.scale.enabled)
                  const DataColumn(label: Text('Desempeño')),
              ],
              rows: students.map((s) {
                final defInfo = GradeCalculator.finalGradeInfo(
                  ctrl.yearData,
                  s.id,
                  course.id,
                  ctrl.period,
                  passMark: ctrl.state.settings.pass,
                  absMin: ctrl.state.settings.absMin,
                );
                final defLevel = GradeCalculator.levelForGrade(
                  defInfo.value,
                  ctrl.state.settings.scale,
                );
                final low = defInfo.value != null &&
                    defInfo.value! < ctrl.state.settings.pass;
                return DataRow(cells: [
                  DataCell(Text(
                    ctrl.displayName(s),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  )),
                  ...cats.map((c) {
                    final av = GradeCalculator.categoryAverage(
                      ctrl.yearData,
                      s.id,
                      course.id,
                      c.id,
                      ctrl.period,
                      absMin: ctrl.state.settings.absMin,
                    );
                    return DataCell(Text(GradeCalculator.formatNote(av)));
                  }),
                  DataCell(Text(
                    '${GradeCalculator.formatNote(defInfo.value)}${defInfo.recovered ? " (R)" : ""}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: low ? cs.error : cs.primary,
                    ),
                  )),
                  if (ctrl.state.settings.scale.enabled)
                    DataCell(Text(
                      defLevel?.shortLabel ?? '–',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: defLevel != null
                            ? parseHexColor(defLevel.colorHex, cs.primary)
                            : cs.onSurfaceVariant,
                      ),
                    )),
                ]);
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showGradeSheet(
    BuildContext context,
    Activity act,
    Student s,
  ) async {
    final raw = ctrl.yearData.grades['${act.id}|${s.id}'];
    final textCtrl = TextEditingController(
      text: raw != null ? GradeCalculator.formatNote(raw) : '',
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: ctrl,
        builder: (ctx, _) {
          final isMiss = ctrl.yearData.missing['${act.id}|${s.id}'] == true;
          final abs = GradeCalculator.absInfo(ctrl.yearData, act, s.id);
          final ex = GradeCalculator.exInfo(ctrl.yearData, act, s.id);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    ctrl.displayName(s),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text('${act.name} · ${act.date}',
                      style: Theme.of(ctx).textTheme.bodySmall),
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
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                'Otra nota (${GradeCalculator.formatNote(ctrl.state.settings.scale.minGrade)} a ${GradeCalculator.formatNote(ctrl.state.settings.scale.maxGrade)})',
                          ),
                          onSubmitted: (_) => _commitGrade(ctx, act, s, textCtrl.text),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => _commitGrade(ctx, act, s, textCtrl.text),
                        child: const Text('Guardar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('No entregó'),
                        selected: isMiss,
                        onSelected: (_) => ctrl.toggleMissing(act.id, s.id),
                      ),
                      FilterChip(
                        label: Text(
                          abs.isAbsent ? 'No presente ✓' : 'Marcar no presente',
                        ),
                        selected: abs.isAbsent,
                        onSelected: (_) => ctrl.toggleAbsent(act, s.id),
                      ),
                      if (ex.isExempt && ex.source == 'manual')
                        ActionChip(
                          label: const Text('Quitar exención'),
                          onPressed: () => ctrl.clearExemption(act.id, s.id),
                        )
                      else
                        ActionChip(
                          label: const Text('Justificar / eximir'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showExemptionDialog(context, act, s);
                          },
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.checklist_rtl, size: 16),
                        label: const Text('Evaluar con rúbrica'),
                        onPressed: () {
                          final list = ctrl.currentStudents;
                          final si = list.indexWhere((e) => e.id == s.id);
                          Navigator.pop(ctx);
                          showRubricEvalSheet(
                            context: context,
                            ctrl: ctrl,
                            activity: act,
                            students: list,
                            initialIndex: si < 0 ? 0 : si,
                          );
                        },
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
  }

  void _commitGrade(BuildContext ctx, Activity act, Student s, String text) {
    if (text.trim().isEmpty) {
      ctrl.setGrade(act.id, s.id, null);
      Navigator.pop(ctx);
      return;
    }
    final parsed = ctrl.parseGrade(text);
    if (parsed != null) {
      ctrl.setGrade(act.id, s.id, parsed);
      Navigator.pop(ctx);
    }
  }

  Future<void> _showExemptionDialog(
    BuildContext context,
    Activity act,
    Student s,
  ) async {
    var reason = 'med';
    final noteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Justificar / eximir · ${s.shortName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...GradeCalculator.exemptionLabels.entries.map((e) {
                  return RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: e.key,
                    groupValue: reason,
                    title: Text(e.value),
                    onChanged: (v) {
                      if (v != null) setState(() => reason = v);
                    },
                  );
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Observación (opcional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                ctrl.setExemption(act.id, s.id, reason, noteCtrl.text);
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startQuickCapture(
    BuildContext context,
    Activity act,
    List<Student> students,
  ) async {
    if (students.isEmpty) return;
    var index = students.indexWhere(
      (s) => !ctrl.yearData.grades.containsKey('${act.id}|${s.id}'),
    );
    if (index < 0) index = 0;

    final tc = TextEditingController();
    void loadIdx(int i) {
      final g = ctrl.yearData.grades['${act.id}|${students[i].id}'];
      tc.text = g != null ? GradeCalculator.formatNote(g) : '';
      tc.selection = TextSelection(baseOffset: 0, extentOffset: tc.text.length);
    }

    loadIdx(index);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final st = students[index];
          final last = index >= students.length - 1;
          final ex = GradeCalculator.exInfo(ctrl.yearData, act, st.id);
          final abs = GradeCalculator.absInfo(ctrl.yearData, act, st.id);

          bool commit() {
            final v = tc.text.trim();
            if (v.isEmpty) {
              ctrl.setGrade(act.id, st.id, null);
              return true;
            }
            final parsed = GradeCalculator.parseNote(v);
            if (parsed == null) return false;
            ctrl.setGrade(act.id, st.id, parsed);
            return true;
          }

          void goNext() {
            if (!commit()) return;
            if (last) {
              Navigator.pop(ctx);
            } else {
              setState(() {
                index++;
                loadIdx(index);
              });
            }
          }

          return AlertDialog(
            title: Text('Captura rápida · ${act.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Estudiante ${index + 1} de ${students.length}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  ctrl.displayName(st),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (ex.isExempt || abs.isAbsent)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      ex.isExempt ? 'Eximido' : 'No presente ese día',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: tc,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(hintText: '1,0 a 5,0'),
                  onSubmitted: (_) => goNext(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: index == 0
                    ? null
                    : () {
                        if (!commit()) return;
                        setState(() {
                          index--;
                          loadIdx(index);
                        });
                      },
                child: const Text('Anterior'),
              ),
              TextButton(
                onPressed: () {
                  commit();
                  Navigator.pop(ctx);
                },
                child: const Text('Finalizar'),
              ),
              FilledButton(
                onPressed: goNext,
                child: Text(last ? 'Guardar y cerrar' : 'Siguiente'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showActivityDialog(
    BuildContext context, {
    Activity? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var date = existing?.date ?? GradeCalculator.todayIso();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nueva actividad' : 'Editar actividad'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  hintText: 'Ej.: Taller de laboratorio 3',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final initial = DateTime.tryParse(date) ?? DateTime.now();
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: initial,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() => date = GradeCalculator.todayIso(picked));
                  }
                },
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('Fecha: $date'),
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(ctx).colorScheme.error,
                ),
                onPressed: () {
                  ctrl.deleteActivity(existing.id);
                  Navigator.pop(ctx);
                },
                child: const Text('Eliminar'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isNotEmpty) {
                  if (existing == null) {
                    ctrl.addActivity(nameCtrl.text, date: date);
                  } else {
                    ctrl.updateActivity(existing.id, nameCtrl.text, date);
                  }
                  Navigator.pop(ctx);
                }
              },
              child: Text(existing == null ? 'Crear' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBulkGradeDialog(BuildContext context, Activity act) async {
    final noteCtrl = TextEditingController(text: '5,0');
    var onlyEmpty = true;
    var skipAbs = true;
    var skipMiss = false;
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
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: onlyEmpty,
                title: const Text('Solo a quienes no tienen nota'),
                onChanged: (v) => setState(() => onlyEmpty = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: skipAbs,
                title: const Text('Omitir no presentes ese día'),
                onChanged: (v) => setState(() => skipAbs = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: skipMiss,
                title: const Text('Omitir marcados como "No entregó"'),
                onChanged: (v) => setState(() => skipMiss = v ?? false),
              ),
              const Text(
                'Los estudiantes eximidos se omiten siempre.',
                style: TextStyle(fontSize: 12),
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
                  final applied = ctrl.applyGradeToAll(
                    act,
                    n,
                    onlyEmpty: onlyEmpty,
                    skipAbsent: skipAbs,
                    skipMissing: skipMiss,
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Nota aplicada a $applied estudiante(s)'),
                    ),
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
