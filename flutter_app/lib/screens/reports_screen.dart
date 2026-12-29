import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/excel_export_service.dart';
import '../services/grade_calculator.dart';
import '../services/notice_service.dart';
import '../services/pdf_service.dart';
import '../state/app_controller.dart';

class ReportsScreen extends StatefulWidget {
  final AppController ctrl;
  final String initialTab; // inf | av | pdf

  const ReportsScreen({super.key, required this.ctrl, this.initialTab = 'inf'});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late String _tab;
  String _reportType = 'inasistencia';
  bool _pdfGrades = true;
  bool _pdfAtt = true;
  bool _pdfUni = true;
  bool _pdfObs = true;
  bool _pdfAllPeriods = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final course = ctrl.currentCourse;
        final pending = ctrl.pendingNotices;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Informes · ${course?.name ?? ""}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: course == null
              ? const Center(child: Text('Primero crea o importa un curso.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        const ButtonSegment(value: 'inf', label: Text('Informes')),
                        ButtonSegment(
                          value: 'av',
                          label: Text('Avisos (${pending.length})'),
                        ),
                        const ButtonSegment(value: 'pdf', label: Text('PDF')),
                      ],
                      selected: {_tab},
                      onSelectionChanged: (s) => setState(() => _tab = s.first),
                    ),
                    const SizedBox(height: 12),
                    if (_tab == 'inf')
                      ..._buildReportsTab(context, ctrl, course)
                    else if (_tab == 'av')
                      ..._buildNoticesTab(context, ctrl, pending)
                    else
                      ..._buildPdfTab(context, ctrl, course),
                  ],
                ),
        );
      },
    );
  }

  List<Widget> _buildReportsTab(
    BuildContext context,
    AppController ctrl,
    Course course,
  ) {
    final tpl = NoticeService.templateText(ctrl.state, _reportType);
    final recipients = ctrl.currentStudents.where((s) {
      final att = GradeCalculator.studentAttendancePeriod(
        ctrl.yearData,
        s.id,
        course.id,
        ctrl.period,
        ctrl.state.settings,
      );
      final def = GradeCalculator.finalGrade(
        ctrl.yearData,
        s.id,
        course.id,
        ctrl.period,
        passMark: ctrl.state.settings.pass,
        absMin: ctrl.state.settings.absMin,
      );
      switch (_reportType) {
        case 'inasistencia':
          return (att.absent + att.skipped) >= ctrl.state.settings.umbral;
        case 'uniforme':
          return att.uniformIssues > 0;
        case 'rendimiento':
          return def != null && def < ctrl.state.settings.pass;
        case 'felicitacion':
          return def != null && def >= 4.5;
        default:
          return true;
      }
    }).toList();

    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: NoticeService.reportTemplates.entries.map((e) {
            return Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 8),
              child: ChoiceChip(
                label: Text(e.value.name),
                selected: _reportType == e.key,
                onSelected: (_) => setState(() => _reportType = e.key),
              ),
            );
          }).toList(),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Plantilla de mensaje',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _editTemplateDialog(context, _reportType),
                    child: const Text('Editar'),
                  ),
                  TextButton(
                    onPressed: () => ctrl.resetTemplate(_reportType),
                    child: const Text('Restablecer'),
                  ),
                ],
              ),
              Text(tpl, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Destinatarios sugeridos (${recipients.length})',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      if (recipients.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Ningún estudiante cumple esta situación actualmente.'),
          ),
        )
      else
        ...recipients.map((s) {
          final msg = NoticeService.fillTemplate(
            state: ctrl.state,
            template: tpl,
            student: s,
            course: course,
            period: ctrl.period,
          );
          final title = NoticeService.reportTemplates[_reportType]?.name ?? 'Informe';
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ctrl.displayName(s),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    s.guardian.name.isEmpty
                        ? 'Sin acudiente'
                        : '${s.guardian.name}${s.guardian.phone.isNotEmpty ? " · ${s.guardian.phone}" : ""}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(msg, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (NoticeService.cleanPhone(s, ctrl.state.settings.pais)
                          .isNotEmpty) ...[
                        FilledButton.tonal(
                          onPressed: () => NoticeService.openWhatsApp(
                            s,
                            ctrl.state.settings.pais,
                            msg,
                          ),
                          child: const Text('WhatsApp'),
                        ),
                        OutlinedButton(
                          onPressed: () => NoticeService.openSms(
                            s,
                            ctrl.state.settings.pais,
                            msg,
                          ),
                          child: const Text('SMS'),
                        ),
                      ],
                      if (s.guardian.email.isNotEmpty)
                        OutlinedButton(
                          onPressed: () =>
                              NoticeService.openEmail(s, title, msg),
                          child: const Text('Correo'),
                        ),
                      OutlinedButton(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: msg));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Mensaje copiado')),
                            );
                          }
                        },
                        child: const Text('Copiar'),
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            _generateStudentPdf(context, ctrl, course, s),
                        child: const Text('PDF'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
    ];
  }

  List<Widget> _buildNoticesTab(
    BuildContext context,
    AppController ctrl,
    List<PendingNotice> pending,
  ) {
    final studentsById = {for (final s in ctrl.yearData.students) s.id: s};
    final coursesById = {for (final c in ctrl.yearData.courses) c.id: c};

    return [
      Text(
        'Avisos pendientes por enviar (${pending.length})',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      if (pending.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Text('No hay avisos pendientes.'),
          ),
        )
      else
        ...pending.map((a) {
          final s = studentsById[a.studentId];
          final c = coursesById[a.courseId];
          if (s == null || c == null) return const SizedBox.shrink();
          final evMeta = NoticeService.eventTemplates[a.event];
          final tpl = NoticeService.templateText(ctrl.state, 'ev_${a.event}');
          final msg = NoticeService.fillTemplate(
            state: ctrl.state,
            template: tpl,
            student: s,
            course: c,
            period: ctrl.period,
            dateIso: a.date.isEmpty ? null : a.date,
            activityId: a.activityId,
            obsId: a.obsId,
          );
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(evMeta?.label ?? a.event),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ctrl.displayName(s),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(msg, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (NoticeService.cleanPhone(s, ctrl.state.settings.pais)
                          .isNotEmpty)
                        FilledButton(
                          onPressed: () {
                            NoticeService.openWhatsApp(
                              s,
                              ctrl.state.settings.pais,
                              msg,
                            );
                            ctrl.markNoticeSent(a.id);
                          },
                          child: const Text('WhatsApp'),
                        ),
                      OutlinedButton(
                        onPressed: () => ctrl.markNoticeSent(a.id),
                        child: const Text('Ya lo avisé'),
                      ),
                      TextButton(
                        onPressed: () => ctrl.dismissNotice(a.id),
                        child: const Text('Descartar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      const SizedBox(height: 14),
      const Text(
        'Cuándo preparar avisos automáticos',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Card(
        child: Column(
          children: NoticeService.eventTemplates.entries.map((e) {
            return SwitchListTile(
              title: Text(e.value.name),
              value: ctrl.state.settings.avisosCfg[e.key] == true,
              onChanged: (v) => ctrl.setNoticeEnabled(e.key, v),
            );
          }).toList(),
        ),
      ),
    ];
  }

  List<Widget> _buildPdfTab(
    BuildContext context,
    AppController ctrl,
    Course course,
  ) {
    final obsCtrl = TextEditingController(text: ctrl.state.settings.pdfObs);
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Secciones del informe PDF del estudiante',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _pdfGrades,
                title: const Text('Notas y definitiva'),
                onChanged: (v) => setState(() => _pdfGrades = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _pdfAtt,
                title: const Text('Récord de asistencia'),
                onChanged: (v) => setState(() => _pdfAtt = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _pdfUni,
                title: const Text('Uniforme'),
                onChanged: (v) => setState(() => _pdfUni = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _pdfObs,
                title: const Text('Observador de convivencia'),
                onChanged: (v) => setState(() => _pdfObs = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _pdfAllPeriods,
                title: const Text('Incluir todos los periodos del año'),
                onChanged: (v) => setState(() => _pdfAllPeriods = v ?? false),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: obsCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Observación general para el PDF (opcional)',
                ),
                onChanged: ctrl.setPdfObs,
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () async {
                  final path = await ExcelExportService.exportCourseWorkbook(
                    state: ctrl.state,
                    course: course,
                    period: ctrl.period,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Libro Excel (.xlsx) listo: $path')),
                    );
                  }
                },
                icon: const Icon(Icons.table_view_outlined, size: 18),
                label: Text('Exportar libro Excel (.xlsx) · ${course.name}'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      ...ctrl.currentStudents.map((s) {
        final def = GradeCalculator.finalGrade(
          ctrl.yearData,
          s.id,
          course.id,
          ctrl.period,
          passMark: ctrl.state.settings.pass,
          absMin: ctrl.state.settings.absMin,
        );
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(
              ctrl.displayName(s),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text('Definitiva P${ctrl.period}: ${GradeCalculator.formatNote(def)}'),
            trailing: FilledButton.tonalIcon(
              onPressed: () => _generateStudentPdf(context, ctrl, course, s),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('PDF'),
            ),
          ),
        );
      }),
    ];
  }

  Future<void> _generateStudentPdf(
    BuildContext context,
    AppController ctrl,
    Course course,
    Student s,
  ) async {
    try {
      final bytes = await PdfService.buildStudentReportPdf(
        state: ctrl.state,
        student: s,
        course: course,
        period: ctrl.period,
        allPeriods: _pdfAllPeriods,
        includeGrades: _pdfGrades,
        includeAttendance: _pdfAtt,
        includeUniform: _pdfUni,
        includeObs: _pdfObs,
      );
      final path = await PdfService.shareOrSavePdf(
        bytes,
        'Informe-${s.name}-${course.name}-${_pdfAllPeriods ? "anual" : "P${ctrl.period}"}.pdf',
        title: 'Informe · ${s.name}',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF listo: $path')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al generar PDF: $e')),
        );
      }
    }
  }

  Future<void> _editTemplateDialog(BuildContext context, String key) async {
    final tc = TextEditingController(
      text: NoticeService.templateText(widget.ctrl.state, key),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar plantilla'),
        content: TextField(controller: tc, maxLines: 6),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              widget.ctrl.setTemplate(key, tc.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
