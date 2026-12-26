import 'package:flutter/material.dart';
import '../services/pdf_service.dart';
import '../state/app_controller.dart';

class ObserverScreen extends StatefulWidget {
  final AppController ctrl;

  const ObserverScreen({super.key, required this.ctrl});

  @override
  State<ObserverScreen> createState() => _ObserverScreenState();
}

class _ObserverScreenState extends State<ObserverScreen> {
  String _typeFilter = '';

  static const _typeLabels = {
    'pos': ('Positiva', Color(0xFF0B6B55)),
    'neg': ('Llamado', Color(0xFFA12A2A)),
    'neu': ('Seguimiento', Color(0xFF1F4E8C)),
  };

  static const _catLabels = {
    'part': 'Participación destacada',
    'ayuda': 'Compañerismo / solidaridad',
    'lider': 'Liderazgo positivo',
    'indisc': 'Indisciplina en clase',
    'cel': 'Uso indebido de celular',
    'resp': 'Falta de respeto',
    'acuerdo': 'Compromiso pedagógico',
    'cita': 'Citación a acudiente',
    'otro': 'Observación general',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final course = ctrl.currentCourse;
        final list = ctrl.observationsForCurrentCourse(typeFilter: _typeFilter);
        final studentsById = {for (final s in ctrl.yearData.students) s.id: s};

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Observador · ${course?.name ?? ""}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              if (course != null)
                IconButton(
                  tooltip: 'Exportar Observador en PDF',
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: () async {
                    try {
                      final bytes = await PdfService.buildObserverPdf(
                        state: ctrl.state,
                        course: course,
                        period: ctrl.period,
                      );
                      final path = await PdfService.shareOrSavePdf(
                        bytes,
                        'Observador-${course.name}-P${ctrl.period}.pdf',
                        title: 'Observador · ${course.name}',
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
                ),
            ],
          ),
          floatingActionButton: course == null || ctrl.currentStudents.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _showNewObsDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Anotación'),
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: '', label: Text('Todas')),
                  ButtonSegment(value: 'pos', label: Text('Positivas')),
                  ButtonSegment(value: 'neg', label: Text('Llamados')),
                  ButtonSegment(value: 'neu', label: Text('Seguim.')),
                ],
                selected: {_typeFilter},
                onSelectionChanged: (s) => setState(() => _typeFilter = s.first),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No hay anotaciones con este filtro.'),
                  ),
                )
              else
                ...list.map((o) {
                  final st = studentsById[o.studentId];
                  final meta = _typeLabels[o.type] ??
                      ('Seguimiento', const Color(0xFF1F4E8C));
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: meta.$2.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  meta.$1,
                                  style: TextStyle(
                                    color: meta.$2,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _catLabels[o.cat] ?? o.cat,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                o.date,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            st?.name ?? 'Estudiante',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (o.note.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(o.note),
                          ],
                          if (o.commitment.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Compromiso: ${o.commitment}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              FilterChip(
                                label: Text(
                                  o.ack ? 'Acudiente avisado ✓' : 'Marcar avisado',
                                ),
                                selected: o.ack,
                                onSelected: (_) => ctrl.toggleObservationAck(o.id),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => ctrl.deleteObservation(o.id),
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

  Future<void> _showNewObsDialog(BuildContext context) async {
    final ctrl = widget.ctrl;
    final students = ctrl.currentStudents;
    var selectedSid = students.first.id;
    var type = 'neg';
    var cat = 'indisc';
    var queueNotice = true;
    final noteCtrl = TextEditingController();
    final actCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nueva anotación'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedSid,
                  decoration: const InputDecoration(labelText: 'Estudiante'),
                  items: students
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => selectedSid = v);
                  },
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'pos', label: Text('Positiva')),
                    ButtonSegment(value: 'neg', label: Text('Llamado')),
                    ButtonSegment(value: 'neu', label: Text('Seguim.')),
                  ],
                  selected: {type},
                  onSelectionChanged: (s) => setState(() {
                    type = s.first;
                    cat = type == 'pos'
                        ? 'part'
                        : (type == 'neg' ? 'indisc' : 'acuerdo');
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descripción de lo sucedido',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: actCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Compromiso pedagógico (opcional)',
                  ),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: queueNotice,
                  title: const Text('Preparar aviso para el acudiente'),
                  onChanged: (v) => setState(() => queueNotice = v ?? false),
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
                ctrl.addObservation(
                  studentId: selectedSid,
                  type: type,
                  cat: cat,
                  note: noteCtrl.text,
                  commitment: actCtrl.text,
                  queueGuardianNotice: queueNotice,
                );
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
