import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../services/media_storage_service.dart';
import '../services/pdf_service.dart';
import '../state/app_controller.dart';
import '../widgets/analytics_widgets.dart';
import '../widgets/student_avatar.dart';
import 'criteria_screen.dart';
import 'observer_screen.dart';

class StudentProfileScreen extends StatefulWidget {
  final AppController ctrl;
  final String studentId;

  const StudentProfileScreen({
    super.key,
    required this.ctrl,
    required this.studentId,
  });

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  bool _busyMedia = false;

  AppController get ctrl => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final s = ctrl.studentById(widget.studentId);
        if (s == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Ficha del estudiante')),
            body: const Center(child: Text('Estudiante no encontrado.')),
          );
        }
        final cs = Theme.of(context).colorScheme;
        final courseMatches =
            ctrl.yearData.courses.where((c) => c.id == s.courseId);
        final course = courseMatches.isEmpty ? null : courseMatches.first;
        final cfg = ctrl.state.settings;
        final evo = GradeCalculator.studentPeriodEvolution(
          ctrl.yearData,
          s.id,
          s.courseId,
          cfg,
        );
        final criteriaAvgs = GradeCalculator.studentCriteriaAverages(
          ctrl.yearData,
          ctrl.state.criteria,
          s.id,
          s.courseId,
          ctrl.period,
          absMin: cfg.absMin,
        );
        final att = GradeCalculator.studentAttendancePeriod(
          ctrl.yearData,
          s.id,
          s.courseId,
          ctrl.period,
          cfg,
        );
        final obsList = ctrl.yearData.obs
            .where((o) => o.studentId == s.id)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
        final periodComment =
            ctrl.periodCommentFor(s.courseId, ctrl.period, s.id);
        final hasLocalAvatar =
            MediaStorageService.cachedAvatarPath(s.photoFile) != null;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              ctrl.displayName(s),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              if (course != null)
                IconButton(
                  tooltip: 'Generar informe PDF individual',
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: () async {
                    final path = await PdfService.exportStudentReport(
                      state: ctrl.state,
                      course: course,
                      student: s,
                      period: ctrl.period,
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
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              // ---------- Encabezado con foto local + opción Drive ----------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StudentAvatar(student: s, radius: 34),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ctrl.displayName(s),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  '${course?.name ?? ""}${s.doc.isNotEmpty ? " · Doc. ${s.doc}" : ""}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (s.guardian.name.isNotEmpty)
                                  Text(
                                    'Acudiente: ${s.guardian.name}${s.guardian.phone.isNotEmpty ? " · ${s.guardian.phone}" : ""}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _busyMedia
                                ? null
                                : () async {
                                    final ok = await ctrl
                                        .pickAndSetStudentPhoto(s.id);
                                    if (ok && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Foto guardada localmente',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.photo_camera_outlined,
                                size: 17),
                            label: Text(hasLocalAvatar
                                ? 'Cambiar foto'
                                : 'Agregar foto'),
                          ),
                          if (s.photoFile.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: _busyMedia
                                  ? null
                                  : () => ctrl.removeStudentPhoto(s.id),
                              icon: const Icon(Icons.delete_outline, size: 17),
                              label: const Text('Quitar'),
                            ),
                          if (ctrl.syncAuth.isConnected &&
                              hasLocalAvatar &&
                              s.photoDriveId.isEmpty)
                            OutlinedButton.icon(
                              onPressed: _busyMedia
                                  ? null
                                  : () => _runMediaOp(
                                        () => ctrl
                                            .uploadStudentPhotoToDrive(s.id),
                                        'Foto subida a Drive para otros equipos',
                                      ),
                              icon: const Icon(Icons.cloud_upload_outlined,
                                  size: 17),
                              label: const Text('Subir foto a Drive'),
                            ),
                          if (ctrl.syncAuth.isConnected &&
                              !hasLocalAvatar &&
                              s.photoDriveId.isNotEmpty)
                            FilledButton.icon(
                              onPressed: _busyMedia
                                  ? null
                                  : () => _runMediaOp(
                                        () => ctrl
                                            .downloadStudentPhotoFromDrive(
                                                s.id),
                                        'Foto descargada desde Drive',
                                      ),
                              icon: const Icon(Icons.cloud_download_outlined,
                                  size: 17),
                              label: const Text('Descargar foto'),
                            ),
                          if (s.photoDriveId.isNotEmpty && hasLocalAvatar)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(Icons.cloud_done, size: 15),
                              label: const Text('Foto en Drive'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ---------- Gráfico de evolución por periodo ----------
              PeriodEvolutionChart(
                title: 'Evolución académica (${ctrl.state.year})',
                points: evo
                    .map((e) => (label: 'P${e.period}', value: e.grade))
                    .toList(),
                minGrade: cfg.scale.minGrade,
                maxGrade: cfg.scale.maxGrade,
                passGrade: cfg.pass,
                accentColor: cs.primary,
              ),
              const SizedBox(height: 12),

              // ---------- Dominio por criterios / competencias / DBA ----------
              if (criteriaAvgs.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dominio por criterios / DBA (Periodo ${ctrl.period})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...criteriaAvgs.map((item) {
                          final col =
                              CriteriaScreen.parseColor(item.criterion.colorHex);
                          final span =
                              (cfg.scale.maxGrade - cfg.scale.minGrade).abs();
                          final frac = span <= 0
                              ? 0.0
                              : ((item.average - cfg.scale.minGrade) / span)
                                  .clamp(0.0, 1.0);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: col.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.criterion.code,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: col,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.criterion.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${GradeCalculator.formatNote(item.average)} (${item.count})',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: item.average < cfg.pass
                                            ? cs.error
                                            : col,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: frac,
                                    minHeight: 7,
                                    color: item.average < cfg.pass
                                        ? cs.error
                                        : col,
                                    backgroundColor:
                                        cs.surfaceContainerHighest,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ---------- Adjuntos y evidencias (local + Drive opcional) ----------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Adjuntos y evidencias',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _busyMedia
                                ? null
                                : () => _addAttachmentDialog(context, s),
                            icon: const Icon(Icons.attach_file, size: 17),
                            label: const Text('Adjuntar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Se guardan localmente en este equipo. Si conectas Google Drive, '
                        'puedes subir los que necesites compartir con otros dispositivos.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      if (s.attachments.isEmpty)
                        Text(
                          'Sin adjuntos (excusas médicas, trabajos o actas).',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        )
                      else
                        ...s.attachments.map(
                          (attItem) => _AttachmentTile(
                            ctrl: ctrl,
                            student: s,
                            attachment: attItem,
                            busy: _busyMedia,
                            onRunOp: _runMediaOp,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ---------- Asistencia + Comentario del periodo + Observador ----------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Asistencia y seguimiento (Periodo ${ctrl.period})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Chip(label: Text('Presentes: ${att.present}')),
                          Chip(label: Text('Faltas: ${att.absent}')),
                          Chip(label: Text('Retardos: ${att.late}')),
                          Chip(label: Text('Evasiones: ${att.skipped}')),
                          if (att.uniformIssues > 0)
                            Chip(label: Text('Uniforme: ${att.uniformIssues}')),
                        ],
                      ),
                      if (periodComment.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Observación del periodo',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(periodComment),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            'Observador (${obsList.length})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ObserverScreen(ctrl: ctrl),
                              ),
                            ),
                            icon: const Icon(Icons.policy_outlined, size: 17),
                            label: const Text('Abrir observador'),
                          ),
                        ],
                      ),
                      ...obsList.take(3).map(
                            (o) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '• ${o.date} [${o.cat}]: ${o.note}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _runMediaOp(
    Future<Object?> Function() op,
    String okMsg,
  ) async {
    setState(() => _busyMedia = true);
    try {
      final res = await op();
      if (mounted && res != null && res != false) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(okMsg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  Future<void> _addAttachmentDialog(BuildContext context, Student s) async {
    final titleCtrl = TextEditingController();
    var kind = 'excusa';
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Adjuntar archivo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Título (opcional)',
                  hintText: 'Ej.: Excusa médica 15 abril',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: const [
                  DropdownMenuItem(value: 'excusa', child: Text('Excusa médica')),
                  DropdownMenuItem(value: 'evidencia', child: Text('Evidencia / trabajo')),
                  DropdownMenuItem(value: 'acta', child: Text('Acta / compromiso')),
                  DropdownMenuItem(value: 'otro', child: Text('Otro')),
                ],
                onChanged: (v) {
                  if (v != null) setD(() => kind = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Elegir archivo'),
            ),
          ],
        ),
      ),
    );
    if (proceed == true) {
      final added = await ctrl.pickAndAddStudentAttachment(
        s.id,
        title: titleCtrl.text,
        kind: kind,
      );
      if (added != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Adjunto guardado: ${added.title}')),
        );
      }
    }
    titleCtrl.dispose();
  }
}

class _AttachmentTile extends StatelessWidget {
  final AppController ctrl;
  final Student student;
  final StudentAttachment attachment;
  final bool busy;
  final Future<void> Function(Future<Object?> Function() op, String okMsg)
      onRunOp;

  const _AttachmentTile({
    required this.ctrl,
    required this.student,
    required this.attachment,
    required this.busy,
    required this.onRunOp,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: MediaStorageService.attachmentFile(
        student.id,
        attachment.fileName,
      ),
      builder: (context, snap) {
        final file = snap.data;
        final existsLocally = file != null && file.existsSync();
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            attachment.kind == 'excusa'
                ? Icons.medical_information_outlined
                : (attachment.kind == 'acta'
                    ? Icons.description_outlined
                    : Icons.insert_drive_file_outlined),
          ),
          title: Text(
            attachment.title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          subtitle: Text(
            '${attachment.kind} · ${attachment.date} · '
            '${existsLocally ? "Local" : "Solo en Drive"}'
            '${attachment.driveFileId.isNotEmpty ? " · En Drive" : ""}',
          ),
          trailing: Wrap(
            spacing: 2,
            children: [
              if (existsLocally)
                IconButton(
                  tooltip: 'Compartir / abrir',
                  icon: const Icon(Icons.share_outlined, size: 19),
                  onPressed: () => Share.shareXFiles(
                    [XFile(file.path)],
                    subject: attachment.title,
                  ),
                ),
              if (ctrl.syncAuth.isConnected &&
                  existsLocally &&
                  attachment.driveFileId.isEmpty)
                IconButton(
                  tooltip: 'Subir a Google Drive',
                  icon: const Icon(Icons.cloud_upload_outlined, size: 19),
                  onPressed: busy
                      ? null
                      : () => onRunOp(
                            () => ctrl.uploadAttachmentToDrive(
                              student.id,
                              attachment.id,
                            ),
                            'Adjunto subido a Google Drive',
                          ),
                ),
              if (ctrl.syncAuth.isConnected &&
                  !existsLocally &&
                  attachment.driveFileId.isNotEmpty)
                IconButton(
                  tooltip: 'Descargar desde Google Drive',
                  icon: const Icon(Icons.cloud_download_outlined, size: 19),
                  onPressed: busy
                      ? null
                      : () => onRunOp(
                            () => ctrl.downloadAttachmentFromDrive(
                              student.id,
                              attachment.id,
                            ),
                            'Adjunto descargado localmente',
                          ),
                ),
              IconButton(
                tooltip: 'Eliminar adjunto',
                icon: const Icon(Icons.delete_outline, size: 19),
                onPressed: busy
                    ? null
                    : () => ctrl.deleteStudentAttachment(
                          student.id,
                          attachment.id,
                        ),
              ),
            ],
          ),
        );
      },
    );
  }
}
