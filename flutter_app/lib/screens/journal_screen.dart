import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../services/pdf_service.dart';
import '../state/app_controller.dart';

class JournalScreen extends StatefulWidget {
  final AppController ctrl;
  final String? initialCourseId;

  const JournalScreen({super.key, required this.ctrl, this.initialCourseId});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  String _courseFilter = ''; // '' = todos
  int _periodFilter = 0; // 0 = todos
  String _query = '';

  AppController get ctrl => widget.ctrl;

  @override
  void initState() {
    super.initState();
    _courseFilter = widget.initialCourseId ?? ctrl.currentCourse?.id ?? '';
  }

  static const _statusLabels = {
    'hecha': 'Realizada',
    'parcial': 'Parcial',
    'reprogramada': 'Reprogramada',
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final courses = ctrl.yearData.courses;
        final courseById = {for (final c in courses) c.id: c};
        final entries = ctrl
            .journalEntries(
              courseId: _courseFilter.isEmpty ? null : _courseFilter,
              periodFilter: _periodFilter,
            )
            .where((e) {
          if (_query.trim().isEmpty) return true;
          final q = _query.trim().toLowerCase();
          return e.topic.toLowerCase().contains(q) ||
              e.pending.toLowerCase().contains(q) ||
              e.notes.toLowerCase().contains(q) ||
              e.date.contains(q);
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Diario de clase',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              IconButton(
                tooltip: 'Exportar diario en PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: entries.isEmpty
                    ? null
                    : () async {
                        final path = await PdfService.exportJournalPdf(
                          state: ctrl.state,
                          entries: entries,
                          courseName: _courseFilter.isEmpty
                              ? 'Todos los cursos'
                              : (courseById[_courseFilter]?.name ?? ''),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('PDF generado: $path')),
                          );
                        }
                      },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: courses.isEmpty
                ? null
                : () => _showEntryDialog(context),
            icon: const Icon(Icons.edit_note),
            label: const Text('Registrar clase'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: courseById.containsKey(_courseFilter)
                                ? _courseFilter
                                : '',
                            decoration: const InputDecoration(
                              labelText: 'Curso',
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text('Todos los cursos'),
                              ),
                              ...courses.map(
                                (c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(c.name),
                                ),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _courseFilter = v ?? ''),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 120,
                          child: DropdownButtonFormField<int>(
                            value: _periodFilter,
                            decoration: const InputDecoration(
                              labelText: 'Periodo',
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: 0,
                                child: Text('Todos'),
                              ),
                              ...List.generate(
                                ctrl.state.settings.nper,
                                (i) => DropdownMenuItem(
                                  value: i + 1,
                                  child: Text('P${i + 1}'),
                                ),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _periodFilter = v ?? 0),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search, size: 19),
                        hintText: 'Buscar tema, pendientes o fecha...',
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.menu_book_outlined,
                                size: 48,
                                color: cs.primary,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Sin entradas en el diario de clase',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Registra lo trabajado en cada sesión, lo que quedó pendiente '
                                'y novedades del grupo. Puedes traer temas directo desde Planeación.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                        itemCount: entries.length,
                        itemBuilder: (context, i) {
                          final e = entries[i];
                          final courseName =
                              courseById[e.courseId]?.name ?? 'Curso';
                          final holiday = ctrl.holidayForDate(e.date);
                          Color statusBg;
                          Color statusFg;
                          switch (e.status) {
                            case 'parcial':
                              statusBg =
                                  const Color(0xFFF59E0B).withValues(alpha: 0.18);
                              statusFg = const Color(0xFF92400E);
                              break;
                            case 'reprogramada':
                              statusBg = cs.errorContainer;
                              statusFg = cs.onErrorContainer;
                              break;
                            default:
                              statusBg =
                                  const Color(0xFF1EB980).withValues(alpha: 0.16);
                              statusFg = const Color(0xFF0B6B55);
                          }
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () =>
                                  _showEntryDialog(context, existing: e),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          '${e.date} · $courseName · P${e.period}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: cs.primary,
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            _statusLabels[e.status] ?? e.status,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: statusFg,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (holiday != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Día inhábil: ${holiday.name}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: cs.tertiary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Text(
                                      e.topic,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (e.pending.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.pending_actions,
                                            size: 15,
                                            color: cs.secondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Pendiente: ${e.pending}',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: cs.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (e.notes.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        e.notes,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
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

  Future<void> _showEntryDialog(
    BuildContext context, {
    ClassJournalEntry? existing,
  }) async {
    final courses = ctrl.yearData.courses;
    if (courses.isEmpty) return;
    var courseId = existing?.courseId ??
        (_courseFilter.isNotEmpty ? _courseFilter : courses.first.id);
    if (!courses.any((c) => c.id == courseId)) courseId = courses.first.id;
    var date = existing?.date ?? GradeCalculator.todayIso();
    var status = existing?.status ?? 'hecha';
    final topicCtrl = TextEditingController(text: existing?.topic ?? '');
    final pendingCtrl = TextEditingController(text: existing?.pending ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final planned = ctrl.plannerSummaryForDate(courseId, date);
          final holiday = ctrl.holidayForDate(date);
          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Registrar sesión en diario'
                  : 'Editar entrada del diario',
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      value: courseId,
                      decoration: const InputDecoration(labelText: 'Curso'),
                      items: courses
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setD(() => courseId = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final initial =
                                  DateTime.tryParse(date) ?? DateTime.now();
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: initial,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setD(() =>
                                    date = GradeCalculator.todayIso(picked));
                              }
                            },
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text('Fecha: $date'),
                          ),
                        ),
                        if (planned.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              setD(() {
                                topicCtrl.text = topicCtrl.text.trim().isEmpty
                                    ? planned
                                    : '${topicCtrl.text.trim()}\n$planned';
                              });
                            },
                            icon: const Icon(Icons.download_outlined, size: 16),
                            label: const Text('De planeación'),
                          ),
                        ],
                      ],
                    ),
                    if (holiday != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Nota: $date está marcado como día inhábil (${holiday.name}).',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(ctx).colorScheme.tertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'hecha', label: Text('Realizada')),
                        ButtonSegment(value: 'parcial', label: Text('Parcial')),
                        ButtonSegment(
                          value: 'reprogramada',
                          label: Text('Reprog.'),
                        ),
                      ],
                      selected: {status},
                      onSelectionChanged: (s) => setD(() => status = s.first),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: topicCtrl,
                      maxLines: 3,
                      autofocus: existing == null,
                      decoration: const InputDecoration(
                        labelText: 'Tema / lo trabajado hoy',
                        hintText:
                            'Ej.: Explicación de fracciones equivalentes y taller en parejas...',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: pendingCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Pendientes para la próxima clase',
                        hintText: 'Ej.: Revisar ejercicios 4 y 5, traer regla...',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Observaciones del grupo (opcional)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              if (existing != null)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(ctx).colorScheme.error,
                  ),
                  onPressed: () {
                    ctrl.deleteJournalEntry(existing.id);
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
                  if (topicCtrl.text.trim().isEmpty) return;
                  final p = GradeCalculator.periodOf(date, ctrl.state.settings);
                  ctrl.saveJournalEntry(
                    ClassJournalEntry(
                      id: existing?.id ?? genUid(),
                      courseId: courseId,
                      date: date,
                      period: p,
                      topic: topicCtrl.text.trim(),
                      pending: pendingCtrl.text.trim(),
                      notes: notesCtrl.text.trim(),
                      status: status,
                      ts: existing?.ts ?? DateTime.now().millisecondsSinceEpoch,
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    topicCtrl.dispose();
    pendingCtrl.dispose();
    notesCtrl.dispose();
  }
}
