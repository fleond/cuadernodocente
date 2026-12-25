import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../services/pdf_service.dart';
import '../state/app_controller.dart';

class PlannerScreen extends StatefulWidget {
  final AppController ctrl;
  final String? initialCourseId;

  const PlannerScreen({super.key, required this.ctrl, this.initialCourseId});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  static const _kinds = {
    'clase': 'Clase',
    'actividad': 'Actividad',
    'evaluacion': 'Evaluación',
    'tarea': 'Tarea',
    'otro': 'Otro',
  };

  String _view = 'lista'; // lista | sem | mes
  String _courseFilter = '';
  bool _showDone = false;
  DateTime _anchor = DateTime.now();

  @override
  void initState() {
    super.initState();
    _courseFilter = widget.initialCourseId ?? '';
  }

  DateTime _weekStart(DateTime d) {
    final diff = d.weekday - 1;
    return DateTime(d.year, d.month, d.day - diff);
  }

  List<PlanItem> _filtered(AppController ctrl) {
    final list = ctrl.yearData.plan
        .where((q) => _courseFilter.isEmpty || q.courseId == _courseFilter)
        .toList()
      ..sort((a, b) {
        final da = a.date.isEmpty ? '9999-99-99' : a.date;
        final db = b.date.isEmpty ? '9999-99-99' : b.date;
        return da.compareTo(db);
      });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final items = _filtered(ctrl);
        final courseNames = {
          for (final c in ctrl.yearData.courses) c.id: c.name
        };

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Planeación',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              IconButton(
                tooltip: 'Exportar PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => _exportPdf(context, items),
              ),
              IconButton(
                tooltip: 'Copiar tabla (TSV)',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: () => _copyTsv(context, items, courseNames),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showPlanDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Actividad'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Todos los grupos'),
                        selected: _courseFilter.isEmpty,
                        onSelected: (_) => setState(() => _courseFilter = ''),
                      ),
                    ),
                    ...ctrl.yearData.courses.map((c) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c.name),
                            selected: _courseFilter == c.id,
                            onSelected: (_) =>
                                setState(() => _courseFilter = c.id),
                          ),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'lista', label: Text('Lista')),
                  ButtonSegment(value: 'sem', label: Text('Semana')),
                  ButtonSegment(value: 'mes', label: Text('Mes')),
                ],
                selected: {_view},
                onSelectionChanged: (s) => setState(() => _view = s.first),
              ),
              const SizedBox(height: 10),
              if (_view == 'lista')
                ..._buildListView(context, ctrl, items, courseNames)
              else if (_view == 'sem')
                ..._buildWeekView(context, ctrl, items, courseNames)
              else
                ..._buildMonthView(context, ctrl, items, courseNames),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildListView(
    BuildContext context,
    AppController ctrl,
    List<PlanItem> items,
    Map<String, String> courseNames,
  ) {
    final shown = items.where((q) => _showDone ? q.done : !q.done).toList();
    return [
      Row(
        children: [
          ChoiceChip(
            label: Text(
              'Pendientes (${items.where((q) => !q.done).length})',
            ),
            selected: !_showDone,
            onSelected: (_) => setState(() => _showDone = false),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: Text(
              'Hechas (${items.where((q) => q.done).length})',
            ),
            selected: _showDone,
            onSelected: (_) => setState(() => _showDone = true),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (shown.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_showDone
                ? 'No hay actividades marcadas como hechas.'
                : 'No hay actividades pendientes.'),
          ),
        )
      else
        ...shown.map((q) => _planCard(context, ctrl, q, courseNames)),
    ];
  }

  List<Widget> _buildWeekView(
    BuildContext context,
    AppController ctrl,
    List<PlanItem> items,
    Map<String, String> courseNames,
  ) {
    final start = _weekStart(_anchor);
    final end = start.add(const Duration(days: 6));
    const dNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    return [
      Row(
        children: [
          IconButton(
            onPressed: () =>
                setState(() => _anchor = _anchor.subtract(const Duration(days: 7))),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              '${GradeCalculator.todayIso(start)} al ${GradeCalculator.todayIso(end)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _anchor = DateTime.now()),
            child: const Text('Hoy'),
          ),
          IconButton(
            onPressed: () =>
                setState(() => _anchor = _anchor.add(const Duration(days: 7))),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      ...List.generate(7, (i) {
        final day = start.add(Duration(days: i));
        final iso = GradeCalculator.todayIso(day);
        final dayItems = items.where((q) => q.date == iso).toList();
        final blocks = day.weekday <= 6
            ? ctrl
                .blocksForDay(day.weekday)
                .where(
                    (b) => _courseFilter.isEmpty || b.courseId == _courseFilter)
                .toList()
            : const <ScheduleBlock>[];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${dNames[i]} ${day.day}/${day.month}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          _showPlanDialog(context, presetDate: iso),
                      child: const Text('+ Actividad'),
                    ),
                  ],
                ),
                if (blocks.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: blocks
                        .map((b) => Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '${b.start} · ${courseNames[b.courseId] ?? "Curso"}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ))
                        .toList(),
                  ),
                ...dayItems.map((q) => _planCard(context, ctrl, q, courseNames)),
              ],
            ),
          ),
        );
      }),
    ];
  }

  List<Widget> _buildMonthView(
    BuildContext context,
    AppController ctrl,
    List<PlanItem> items,
    Map<String, String> courseNames,
  ) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(_anchor.year, _anchor.month, 1);
    final start = _weekStart(first);
    final daysInMonth = DateTime(_anchor.year, _anchor.month + 1, 0).day;
    final totalCells = ((daysInMonth + first.weekday - 1) / 7).ceil() * 7;
    const months = [
      '',
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];

    return [
      Row(
        children: [
          IconButton(
            onPressed: () => setState(
              () => _anchor = DateTime(_anchor.year, _anchor.month - 1, 1),
            ),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              '${months[_anchor.month]} ${_anchor.year}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _anchor = DateTime.now()),
            child: const Text('Hoy'),
          ),
          IconButton(
            onPressed: () => setState(
              () => _anchor = DateTime(_anchor.year, _anchor.month + 1, 1),
            ),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: 0.9,
        ),
        itemCount: totalCells,
        itemBuilder: (ctx, i) {
          final d = start.add(Duration(days: i));
          final iso = GradeCalculator.todayIso(d);
          final out = d.month != _anchor.month;
          final dayItems = items.where((q) => q.date == iso).toList();
          final isToday = iso == GradeCalculator.todayIso();
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _showPlanDialog(context, presetDate: iso),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: out
                    ? cs.surfaceContainerLowest
                    : cs.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isToday ? cs.primary : cs.outlineVariant,
                  width: isToday ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${d.day}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: out ? cs.onSurfaceVariant : null,
                    ),
                  ),
                  if (dayItems.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${dayItems.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _planCard(
    BuildContext context,
    AppController ctrl,
    PlanItem q,
    Map<String, String> courseNames,
  ) {
    final cs = Theme.of(context).colorScheme;
    final late = !q.done &&
        q.date.isNotEmpty &&
        q.date.compareTo(GradeCalculator.todayIso()) < 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Checkbox(
          value: q.done,
          onChanged: (_) => ctrl.togglePlanDone(q.id),
        ),
        title: Text(
          q.title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            decoration: q.done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${courseNames[q.courseId] ?? "General"} · ${_kinds[q.kind] ?? q.kind}${q.actId.isNotEmpty ? " · Con nota" : ""} · ${q.date.isEmpty ? "sin fecha" : q.date}${late ? " (atrasada)" : ""}${q.desc.isNotEmpty ? "\n${q.desc}" : ""}',
          style: TextStyle(color: late ? cs.error : null),
        ),
        trailing: IconButton(
          icon: Icon(Icons.delete_outline, color: cs.error),
          onPressed: () => ctrl.deletePlanItem(q.id),
        ),
        onTap: () => _showPlanDialog(context, existing: q),
      ),
    );
  }

  Future<void> _showPlanDialog(
    BuildContext context, {
    PlanItem? existing,
    String? presetDate,
  }) async {
    final ctrl = widget.ctrl;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.desc ?? '');
    final linkCtrl = TextEditingController(text: existing?.link ?? '');
    var kind = existing?.kind ?? 'actividad';
    var date = existing?.date ?? presetDate ?? GradeCalculator.todayIso();
    var createGrade = false;
    final selectedCourses = <String>{
      if (existing != null && existing.courseId.isNotEmpty)
        existing.courseId
      else if (_courseFilter.isNotEmpty)
        _courseFilter
      else if (ctrl.currentCourse != null)
        ctrl.currentCourse!.id,
    };

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nueva actividad' : 'Editar actividad'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    autofocus: existing == null,
                    decoration: const InputDecoration(labelText: 'Título'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: kind,
                    decoration: const InputDecoration(labelText: 'Tipo'),
                    items: _kinds.entries
                        .map((e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => kind = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final init = DateTime.tryParse(date) ?? DateTime.now();
                      final p = await showDatePicker(
                        context: ctx,
                        initialDate: init,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (p != null) {
                        setState(() => date = GradeCalculator.todayIso(p));
                      }
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text('Fecha: ${date.isEmpty ? "sin fecha" : date}'),
                  ),
                  const SizedBox(height: 8),
                  if (existing == null && ctrl.yearData.courses.isNotEmpty) ...[
                    const Text(
                      'Grupos (puedes marcar varios):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: ctrl.yearData.courses.map((c) {
                        return FilterChip(
                          label: Text(c.name),
                          selected: selectedCourses.contains(c.id),
                          onSelected: (on) => setState(() {
                            if (on) {
                              selectedCourses.add(c.id);
                            } else {
                              selectedCourses.remove(c.id);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: createGrade,
                      title: const Text('¿Será una nota? (crear en Notas)'),
                      onChanged: (v) =>
                          setState(() => createGrade = v ?? false),
                    ),
                  ],
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Detalle / materiales (opcional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: linkCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Enlace o recurso (opcional)',
                    ),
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
                if (titleCtrl.text.trim().isEmpty) return;
                if (existing == null) {
                  ctrl.addPlanItems(
                    courseIds: selectedCourses.toList(),
                    title: titleCtrl.text,
                    kind: kind,
                    date: date,
                    desc: descCtrl.text,
                    link: linkCtrl.text,
                    createGradedActivity: createGrade,
                  );
                } else {
                  ctrl.updatePlanItem(existing.copyWith(
                    title: titleCtrl.text.trim(),
                    kind: kind,
                    date: date,
                    desc: descCtrl.text.trim(),
                    link: linkCtrl.text.trim(),
                  ));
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

  Future<void> _exportPdf(BuildContext context, List<PlanItem> items) async {
    try {
      final bytes = await PdfService.buildPlannerPdf(
        state: widget.ctrl.state,
        title: 'Planeación · Año ${widget.ctrl.state.year}',
        items: items,
      );
      final path = await PdfService.shareOrSavePdf(
        bytes,
        'Planeacion-${GradeCalculator.todayIso()}.pdf',
        title: 'Planeación de clases',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF listo: $path')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo generar el PDF: $e')),
        );
      }
    }
  }

  Future<void> _copyTsv(
    BuildContext context,
    List<PlanItem> items,
    Map<String, String> courseNames,
  ) async {
    final rows = [
      ['Fecha', 'Grupo', 'Tipo', 'Actividad', 'Detalle', 'Estado'],
      ...items.map((q) => [
            q.date,
            courseNames[q.courseId] ?? 'General',
            _kinds[q.kind] ?? q.kind,
            q.title,
            q.desc.replaceAll(RegExp(r'[\t\r\n]+'), ' '),
            q.done ? 'Hecha' : 'Pendiente',
          ]),
    ];
    await Clipboard.setData(
      ClipboardData(text: rows.map((r) => r.join('\t')).join('\n')),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Planeación copiada: pégala en Excel o Sheets'),
        ),
      );
    }
  }
}
