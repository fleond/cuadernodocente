import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import 'grade_calculator.dart';

class PdfService {
  static const _brand = PdfColor.fromInt(0xFF0B6B55);
  static const _brandLight = PdfColor.fromInt(0xFFE3F1EC);
  static const _red = PdfColor.fromInt(0xFFA12A2A);
  static const _redLight = PdfColor.fromInt(0xFFFBE3E1);
  static const _amber = PdfColor.fromInt(0xFF8A4B00);
  static const _amberLight = PdfColor.fromInt(0xFFFEF3C7);
  static const _blue = PdfColor.fromInt(0xFF1F4E8C);
  static const _ink = PdfColor.fromInt(0xFF17302A);
  static const _muted = PdfColor.fromInt(0xFF555555);
  static const _line = PdfColor.fromInt(0xFFCCD6D1);

  static const _teamPdfColors = [
    PdfColor.fromInt(0xFF0B6B55),
    PdfColor.fromInt(0xFF1F4E8C),
    PdfColor.fromInt(0xFF8A4B00),
    PdfColor.fromInt(0xFF7A288A),
    PdfColor.fromInt(0xFFA12A2A),
    PdfColor.fromInt(0xFF0E7490),
    PdfColor.fromInt(0xFF4D7C0F),
    PdfColor.fromInt(0xFFB45309),
  ];

  static String sanitizeFileName(String raw) {
    const map = {
      'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
      'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U', 'Ñ': 'N',
    };
    var out = raw;
    map.forEach((k, v) => out = out.replaceAll(k, v));
    out = out.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');
    out = out.replaceAll(RegExp(r'-+'), '-').replaceAll(RegExp(r'^-|-$'), '');
    return out.isEmpty ? 'documento' : out;
  }

  static Future<String> shareOrSavePdf(
    Uint8List bytes,
    String fileName, {
    String title = 'Documento PDF',
  }) async {
    final safeName = sanitizeFileName(fileName);
    final finalName = safeName.endsWith('.pdf') ? safeName : '$safeName.pdf';

    if (Platform.isAndroid || Platform.isIOS) {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$finalName');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([XFile(file.path)], subject: title, text: title);
      return file.path;
    }

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        final loc = await fs.getSaveLocation(
          suggestedName: finalName,
          acceptedTypeGroups: const [
            fs.XTypeGroup(label: 'Documento PDF', extensions: ['pdf']),
          ],
        );
        if (loc != null && loc.path.isNotEmpty) {
          final target = loc.path.toLowerCase().endsWith('.pdf')
              ? loc.path
              : '${loc.path}.pdf';
          final file = File(target);
          await file.writeAsBytes(bytes, flush: true);
          try {
            await launchUrl(Uri.file(file.path));
          } catch (_) {}
          return file.path;
        }
      } catch (_) {}
    }

    final docs = await getApplicationDocumentsDirectory();
    final outDir = Directory('${docs.path}${Platform.pathSeparator}CuadernoDocente');
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final file = File('${outDir.path}${Platform.pathSeparator}$finalName');
    await file.writeAsBytes(bytes, flush: true);
    try {
      await launchUrl(Uri.file(file.path));
    } catch (_) {}
    return file.path;
  }

  static Future<String> exportStudentReport({
    required AppState state,
    required Course course,
    required Student student,
    required int period,
    bool allPeriods = false,
  }) async {
    final bytes = await buildStudentReportPdf(
      state: state,
      student: student,
      course: course,
      period: period,
      allPeriods: allPeriods,
    );
    return shareOrSavePdf(
      bytes,
      'Informe-${student.name}-${course.name}-${allPeriods ? "anual" : "P$period"}.pdf',
      title: 'Informe · ${student.name}',
    );
  }

  static Future<String> exportJournalPdf({
    required AppState state,
    required List<ClassJournalEntry> entries,
    required String courseName,
  }) async {
    final doc = pw.Document();
    final set = state.settings;
    final coursesById = {
      for (final c in state.currentYear.courses) c.id: c.name,
    };

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          _banner(
            title: 'Diario de clase',
            subtitle:
                '${set.institucion.isEmpty ? "Institución educativa" : set.institucion} · $courseName · Año ${state.year}',
            rightText: set.docente.isEmpty
                ? 'Emitido: ${GradeCalculator.todayIso()}'
                : 'Docente: ${set.docente}\n${GradeCalculator.todayIso()}',
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: _line, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.3),
              1: pw.FlexColumnWidth(1.2),
              2: pw.FlexColumnWidth(3.0),
              3: pw.FlexColumnWidth(2.2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _brandLight),
                children: [
                  _th('Fecha'),
                  _th('Curso / Est.'),
                  _th('Lo trabajado'),
                  _th('Pendientes / Obs.'),
                ],
              ),
              ...entries.map((e) {
                final cName = coursesById[e.courseId] ?? '';
                final rightNotes = [
                  if (e.pending.isNotEmpty) 'Pend.: ${e.pending}',
                  if (e.notes.isNotEmpty) e.notes,
                ].join('\n');
                return pw.TableRow(
                  children: [
                    _td('${e.date}\nP${e.period}', bold: true),
                    _td('$cName\n(${e.status})'),
                    _td(e.topic),
                    _td(rightNotes),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
    final bytes = await doc.save();
    return shareOrSavePdf(
      bytes,
      'Diario-clase-$courseName-${state.year}.pdf',
      title: 'Diario de clase · $courseName',
    );
  }

  static Future<Uint8List> buildStudentReportPdf({
    required AppState state,
    required Student student,
    required Course course,
    required int period,
    bool allPeriods = false,
    bool includeGrades = true,
    bool includeAttendance = true,
    bool includeUniform = true,
    bool includeObs = true,
  }) async {
    final y = state.currentYear;
    final set = state.settings;
    final periods =
        allPeriods ? List.generate(set.nper, (i) => i + 1) : [period];
    final doc = pw.Document();

    final defs = periods
        .map((p) => GradeCalculator.finalGrade(
              y,
              student.id,
              course.id,
              p,
              passMark: set.pass,
              absMin: set.absMin,
            ))
        .toList();
    final validDefs = defs.whereType<double>().toList();
    final overallDef = validDefs.isEmpty
        ? null
        : validDefs.reduce((a, b) => a + b) / validDefs.length;
    final overallLevel = GradeCalculator.levelForGrade(overallDef, set.scale);

    final attSum = GradeCalculator.studentAttendancePeriod(
      y,
      student.id,
      course.id,
      allPeriods ? 0 : period,
      set,
    );
    final attPct = attSum.recorded > 0
        ? (((attSum.present + attSum.late) / attSum.recorded) * 100).round()
        : null;

    final evo = GradeCalculator.studentPeriodEvolution(
      y,
      student.id,
      course.id,
      set,
    );
    final evoGradedCount = evo.where((e) => e.grade != null).length;
    final criteriaAvgs = GradeCalculator.studentCriteriaAverages(
      y,
      state.criteria,
      student.id,
      course.id,
      allPeriods ? 0 : period,
      absMin: set.absMin,
    );

    final obsList = y.obs
        .where((o) =>
            o.courseId == course.id &&
            o.studentId == student.id &&
            (allPeriods || GradeCalculator.periodOf(o.date, set) == period))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (ctx) => pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6)),
          ),
          padding: const pw.EdgeInsets.only(top: 6),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Informe · ${student.name} · ${course.name}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
              pw.Text(
                'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          _banner(
            title: 'Informe académico y de convivencia',
            subtitle:
                '${set.institucion.isEmpty ? "Institución educativa" : set.institucion} · ${allPeriods ? "Año ${state.year} (todos los periodos)" : "Año ${state.year} · Periodo $period"}',
            rightText: set.docente.isEmpty
                ? 'Emitido: ${GradeCalculator.todayIso()}'
                : 'Docente: ${set.docente}\n${GradeCalculator.todayIso()}',
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFF6F8F7),
              border: pw.Border.all(color: _line),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  student.name,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Curso: ${course.name}${course.subject.isNotEmpty ? " · Asignatura: ${course.subject}" : ""}${student.doc.isNotEmpty ? " · Doc.: ${student.doc}" : ""}',
                  style: const pw.TextStyle(fontSize: 9.5, color: _muted),
                ),
                if (student.guardian.name.isNotEmpty)
                  pw.Text(
                    'Acudiente: ${student.guardian.name}${student.guardian.phone.isNotEmpty ? " · ${student.guardian.phone}" : ""}',
                    style: const pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            children: [
              if (includeGrades)
                _kpiBox(
                  allPeriods ? 'Prom. definitivo' : 'Definitiva',
                  overallLevel != null
                      ? '${GradeCalculator.formatNote(overallDef)} · ${overallLevel.shortLabel}'
                      : GradeCalculator.formatNote(overallDef),
                  overallDef != null && overallDef < set.pass ? _red : _brand,
                ),
              if (includeAttendance) ...[
                pw.SizedBox(width: 8),
                _kpiBox('Asistencia', attPct == null ? '–' : '$attPct%', _ink),
                pw.SizedBox(width: 8),
                _kpiBox(
                  'Faltas',
                  '${attSum.absent}',
                  attSum.absent > 0 ? _red : _ink,
                ),
                pw.SizedBox(width: 8),
                _kpiBox('Retardos', '${attSum.late}', _ink),
              ],
              if (includeUniform) ...[
                pw.SizedBox(width: 8),
                _kpiBox(
                  'Uniforme',
                  '${attSum.uniformIssues}',
                  attSum.uniformIssues > 0 ? _amber : _ink,
                ),
              ],
            ],
          ),
          if (includeGrades) ...[
            _sectionTitle('Notas'),
            ...periods.map((p) {
              final cats = y.categories[course.id] ?? const <GradeCategory>[];
              final info = GradeCalculator.finalGradeInfo(
                y,
                student.id,
                course.id,
                p,
                passMark: set.pass,
                absMin: set.absMin,
              );
              final rows = <pw.TableRow>[
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFE8EEEB),
                  ),
                  children: [
                    _th('Categoría / actividad'),
                    _th('Fecha'),
                    _th('Nota', align: pw.TextAlign.right),
                  ],
                ),
              ];
              for (final k in cats) {
                final av = GradeCalculator.categoryAverage(
                  y,
                  student.id,
                  course.id,
                  k.id,
                  p,
                  absMin: set.absMin,
                );
                rows.add(pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFF1F5F3),
                  ),
                  children: [
                    _td('${k.name} (${k.pct}%)', bold: true),
                    _td(''),
                    _td(
                      av == null ? 'sin notas' : 'Prom. ${GradeCalculator.formatNote(av)}',
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ));
                for (final a in GradeCalculator.activitiesFor(
                  y,
                  course.id,
                  p,
                  catId: k.id,
                )) {
                  final eff = GradeCalculator.effectiveGrade(
                    y,
                    a,
                    student.id,
                    absMin: set.absMin,
                  );
                  final miss = y.grades['${a.id}|${student.id}'] == null &&
                      y.missing['${a.id}|${student.id}'] == true;
                  final cnt = a.isCount
                      ? y.activityCounts['${a.id}|${student.id}']
                      : null;
                  final val = miss
                      ? 'No entregó'
                      : (eff.kind == 'ex'
                          ? 'Eximido'
                          : (eff.kind == 'min'
                              ? '${GradeCalculator.formatNote(eff.value)} (no presente)'
                              : (cnt != null
                                  ? '${GradeCalculator.formatNote(eff.value)} ($cnt/${a.targetCount})'
                                  : GradeCalculator.formatNote(eff.value))));
                  final rEval = y.rubricEvals['${a.id}|${student.id}'];
                  String rDetail = '';
                  if (rEval != null) {
                    final rMatches =
                        state.rubrics.where((r) => r.id == rEval.rubricId);
                    if (rMatches.isNotEmpty) {
                      final rub = rMatches.first;
                      final parts = <String>[];
                      for (final c in rub.criteria) {
                        final sel = rEval.selections[c.id];
                        final lm = sel == null
                            ? const <RubricLevel>[]
                            : c.levels.where((l) => l.id == sel);
                        if (lm.isNotEmpty) {
                          parts.add('${c.name}: ${lm.first.label}');
                        }
                      }
                      rDetail = parts.join(' · ');
                      if (rEval.note.isNotEmpty) {
                        rDetail = rDetail.isEmpty
                            ? rEval.note
                            : '$rDetail — ${rEval.note}';
                      }
                    }
                  }
                  final gNote = (y.gradeNotes['${a.id}|${student.id}'] ?? '').trim();
                  if (gNote.isNotEmpty && !rDetail.contains(gNote)) {
                    rDetail = rDetail.isEmpty ? gNote : '$rDetail · $gNote';
                  }
                  rows.add(pw.TableRow(children: [
                    _td(rDetail.isEmpty
                        ? '   ${a.name}'
                        : '   ${a.name}\n      [$rDetail]'),
                    _td(a.date),
                    _td(
                      val,
                      align: pw.TextAlign.right,
                      color: miss ||
                              eff.kind == 'min' ||
                              (eff.value != null && eff.value! < set.pass)
                          ? _red
                          : _ink,
                    ),
                  ]));
                }
              }
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (allPeriods)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
                      child: pw.Text(
                        'Periodo $p',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  pw.Table(
                    border: pw.TableBorder.symmetric(
                      inside: const pw.BorderSide(color: _line, width: 0.4),
                    ),
                    columnWidths: const {
                      0: pw.FlexColumnWidth(3),
                      1: pw.FlexColumnWidth(1.2),
                      2: pw.FlexColumnWidth(1.4),
                    },
                    children: rows,
                  ),
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    color: info.value != null && info.value! < set.pass
                        ? _redLight
                        : _brandLight,
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'NOTA DEFINITIVA PERIODO $p${info.recovered ? " (con recuperación)" : ""}',
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          info.value == null
                              ? 'Sin notas'
                              : '${GradeCalculator.formatNote(info.value)} · ${info.value! < set.pass ? "En riesgo" : "Aprobado"}',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: info.value != null && info.value! < set.pass
                                ? _red
                                : _brand,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if ((y.periodComments['${course.id}|$p|${student.id}'] ?? '')
                      .trim()
                      .isNotEmpty) ...[
                    pw.SizedBox(height: 4),
                    pw.Container(
                      padding: const pw.EdgeInsets.all(6),
                      decoration: pw.BoxDecoration(
                        color: const PdfColor.fromInt(0xFFFAFBF9),
                        border: pw.Border.all(color: _line, width: 0.4),
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Text(
                        'Comentarios del periodo $p: ${y.periodComments['${course.id}|$p|${student.id}']!.trim()}',
                        style: const pw.TextStyle(fontSize: 9, color: _ink),
                      ),
                    ),
                  ],
                  pw.SizedBox(height: 8),
                ],
              );
            }),
          ],
          if (includeGrades && evoGradedCount >= 2) ...[
            _sectionTitle('Evolución por periodo (${state.year})'),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFF6F8F7),
                border: pw.Border.all(color: _line, width: 0.6),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: evo.map((pt) {
                  final span = (set.scale.maxGrade - set.scale.minGrade).abs();
                  final frac = (pt.grade == null || span <= 0)
                      ? 0.0
                      : ((pt.grade! - set.scale.minGrade) / span)
                          .clamp(0.05, 1.0);
                  final isLow = pt.grade != null && pt.grade! < set.pass;
                  return pw.Column(
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Text(
                        GradeCalculator.formatNote(pt.grade),
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: isLow ? _red : _brand,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Container(
                        width: 24,
                        height: 46,
                        alignment: pw.Alignment.bottomCenter,
                        color: const PdfColor.fromInt(0xFFE5EAE7),
                        child: pt.grade == null
                            ? pw.SizedBox.shrink()
                            : pw.Container(
                                width: 24,
                                height: 46 * frac,
                                color: isLow ? _red : _brand,
                              ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'P${pt.period}',
                        style: const pw.TextStyle(fontSize: 8.5, color: _muted),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
          if (includeGrades && criteriaAvgs.isNotEmpty) ...[
            _sectionTitle('Dominio por criterios / competencias / DBA'),
            pw.Table(
              border: pw.TableBorder.symmetric(
                inside: const pw.BorderSide(color: _line, width: 0.4),
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.1),
                1: pw.FlexColumnWidth(3.2),
                2: pw.FlexColumnWidth(1.1),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFE8EEEB),
                  ),
                  children: [
                    _th('Código'),
                    _th('Criterio / Competencia'),
                    _th('Promedio', align: pw.TextAlign.right),
                  ],
                ),
                ...criteriaAvgs.map(
                  (cr) => pw.TableRow(
                    children: [
                      _td(cr.criterion.code, bold: true, color: _blue),
                      _td(cr.criterion.name),
                      _td(
                        '${GradeCalculator.formatNote(cr.average)} (${cr.count})',
                        bold: true,
                        align: pw.TextAlign.right,
                        color: cr.average < set.pass ? _red : _brand,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (includeAttendance) ...[
            _sectionTitle('Récord de asistencia'),
            pw.Text(
              'Clases registradas: ${attSum.recorded} · Presente: ${attSum.present} · Retardos: ${attSum.late} · Inasistencias: ${attSum.absent} (justificadas: ${attSum.excused}) · Evasiones: ${attSum.skipped}.',
              style: const pw.TextStyle(fontSize: 9.5, color: _ink),
            ),
          ],
          if (includeObs) ...[
            _sectionTitle('Observador de convivencia'),
            if (obsList.isEmpty)
              pw.Text(
                'Sin anotaciones de convivencia registradas en este periodo.',
                style: const pw.TextStyle(fontSize: 9.5, color: _muted),
              )
            else
              pw.Table(
                border: pw.TableBorder.all(color: _line, width: 0.4),
                columnWidths: const {
                  0: pw.FlexColumnWidth(1.1),
                  1: pw.FlexColumnWidth(1.3),
                  2: pw.FlexColumnWidth(3.6),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFE8EEEB),
                    ),
                    children: [
                      _th('Fecha'),
                      _th('Tipo'),
                      _th('Observación y compromiso'),
                    ],
                  ),
                  ...obsList.map((o) {
                    final tp = o.type == 'pos'
                        ? 'Positiva'
                        : (o.type == 'neg' ? 'Llamado' : 'Seguimiento');
                    final detail = [
                      if (o.note.isNotEmpty) o.note,
                      if (o.commitment.isNotEmpty) 'Compromiso: ${o.commitment}',
                    ].join('\n');
                    return pw.TableRow(children: [
                      _td(o.date),
                      _td(
                        tp,
                        bold: true,
                        color: o.type == 'pos'
                            ? _brand
                            : (o.type == 'neg' ? _red : _blue),
                      ),
                      _td(detail.isEmpty ? o.cat : detail),
                    ]);
                  }),
                ],
              ),
          ],
          if (set.pdfObs.trim().isNotEmpty) ...[
            _sectionTitle('Observaciones del docente'),
            pw.Text(
              set.pdfObs.trim(),
              style: const pw.TextStyle(fontSize: 9.5, color: _ink),
            ),
          ],
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildObserverPdf({
    required AppState state,
    required Course course,
    Student? student,
    int period = 0,
  }) async {
    final y = state.currentYear;
    final set = state.settings;
    final studentsById = {for (final s in y.students) s.id: s};
    final list = y.obs
        .where((o) =>
            o.courseId == course.id &&
            (student == null || o.studentId == student.id) &&
            (period == 0 || GradeCalculator.periodOf(o.date, set) == period))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          _banner(
            title: student != null
                ? 'Hoja del observador del estudiante'
                : 'Observador de convivencia · ${course.name}',
            subtitle:
                '${set.institucion.isEmpty ? "Institución educativa" : set.institucion} · ${period == 0 ? "Año ${state.year}" : "Año ${state.year} · Periodo $period"}',
            rightText: 'Emitido: ${GradeCalculator.todayIso()}',
          ),
          pw.SizedBox(height: 12),
          if (student != null)
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFF6F8F7),
                border: pw.Border.all(color: _line),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    student.name,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Curso: ${course.name}${student.guardian.name.isNotEmpty ? " · Acudiente: ${student.guardian.name}" : ""}',
                    style: const pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
                ],
              ),
            ),
          pw.SizedBox(height: 10),
          if (list.isEmpty)
            pw.Text(
              'No hay anotaciones registradas en este periodo.',
              style: const pw.TextStyle(fontSize: 10, color: _muted),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: _line, width: 0.4),
              columnWidths: student != null
                  ? const {
                      0: pw.FlexColumnWidth(1.1),
                      1: pw.FlexColumnWidth(1.4),
                      2: pw.FlexColumnWidth(3.5),
                    }
                  : const {
                      0: pw.FlexColumnWidth(1.0),
                      1: pw.FlexColumnWidth(1.8),
                      2: pw.FlexColumnWidth(1.2),
                      3: pw.FlexColumnWidth(3.0),
                    },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFE8EEEB),
                  ),
                  children: [
                    _th('Fecha'),
                    if (student == null) _th('Estudiante'),
                    _th('Tipo'),
                    _th('Observación y compromiso'),
                  ],
                ),
                ...list.map((o) {
                  final st = studentsById[o.studentId];
                  final tp = o.type == 'pos'
                      ? 'Positiva'
                      : (o.type == 'neg' ? 'Llamado' : 'Seguimiento');
                  final det = [
                    if (o.note.isNotEmpty) o.note,
                    if (o.commitment.isNotEmpty) 'Compromiso: ${o.commitment}',
                    if (o.ack) '[Acudiente informado]',
                  ].join('\n');
                  return pw.TableRow(children: [
                    _td(o.date),
                    if (student == null) _td(st?.name ?? '', bold: true),
                    _td(
                      tp,
                      bold: true,
                      color: o.type == 'pos'
                          ? _brand
                          : (o.type == 'neg' ? _red : _blue),
                    ),
                    _td(det.isEmpty ? o.cat : det),
                  ]);
                }),
              ],
            ),
          pw.SizedBox(height: 44),
          if (student != null)
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _sigLine('Docente', set.docente),
                _sigLine('Estudiante', student.name),
                _sigLine('Acudiente', student.guardian.name),
              ],
            )
          else
            _sigLine('Docente', set.docente),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildSeatingPdf({
    required AppState state,
    required Course course,
    required List<String?> layout,
    required bool flipped,
    LabConfig? lab,
  }) async {
    final y = state.currentYear;
    final set = state.settings;
    final studentsById = {for (final s in y.students) s.id: s};
    final groups = y.groups[course.id];
    final teamOf = <String, int>{};
    if (groups != null) {
      for (var ti = 0; ti < groups.teams.length; ti++) {
        for (final sid in groups.teams[ti]) {
          teamOf[sid] = ti;
        }
      }
    }

    final doc = pw.Document();
    final cols = set.salonCols;
    final title = lab != null
        ? 'Plano del laboratorio · ${lab.name} · ${course.name}'
        : 'Plano del salón · ${course.name}';

    pw.Widget board(String text) => pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(vertical: 6),
          color: _ink,
          alignment: pw.Alignment.center,
          child: pw.Text(
            text,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        );

    pw.Widget seatBox(String? sid) {
      final s = sid != null ? studentsById[sid] : null;
      final ti = sid != null ? teamOf[sid] : null;
      final borderCol = ti != null
          ? _teamPdfColors[ti % _teamPdfColors.length]
          : (s != null && s.pref ? _amber : _line);
      final bg = s == null
          ? PdfColors.white
          : (s.pref ? _amberLight : const PdfColor.fromInt(0xFFF6F8F7));
      return pw.Container(
        height: 44,
        padding: const pw.EdgeInsets.all(4),
        decoration: pw.BoxDecoration(
          color: bg,
          border: pw.Border.all(color: borderCol, width: ti != null ? 1.4 : 0.7),
          borderRadius: pw.BorderRadius.circular(3),
        ),
        alignment: pw.Alignment.center,
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Text(
              s?.shortName ?? 'Libre',
              maxLines: 1,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight:
                    s != null ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: s != null ? _ink : _muted,
              ),
            ),
            if (ti != null || (s != null && s.pref))
              pw.Text(
                [
                  if (ti != null) 'E${ti + 1}',
                  if (s != null && s.pref) 'Pref.',
                ].join(' · '),
                style: pw.TextStyle(
                  fontSize: 7,
                  color: ti != null
                      ? _teamPdfColors[ti % _teamPdfColors.length]
                      : _amber,
                ),
              ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) {
          final widgets = <pw.Widget>[
            _banner(
              title: title,
              subtitle:
                  '${set.institucion.isEmpty ? "Institución educativa" : set.institucion} · ${flipped ? "Vista docente (invertida)" : "Vista desde el aula"}',
              rightText: 'Emitido: ${GradeCalculator.todayIso()}',
            ),
            pw.SizedBox(height: 10),
          ];

          if (!flipped) {
            widgets.add(board(lab != null
                ? 'MESA DEL DOCENTE · DUCHA DE SEGURIDAD'
                : 'TABLERO · FRENTE DEL SALÓN'));
            widgets.add(pw.SizedBox(height: 8));
          }

          if (lab == null) {
            final rows = layout.isEmpty ? 1 : (layout.length / cols).ceil();
            for (var vr = 0; vr < rows; vr++) {
              final rr = flipped ? (rows - 1 - vr) : vr;
              widgets.add(pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Row(
                  children: List.generate(cols, (vc) {
                    final cc = flipped ? (cols - 1 - vc) : vc;
                    final idx = rr * cols + cc;
                    final sid = idx < layout.length ? layout[idx] : null;
                    return pw.Expanded(
                      child: pw.Padding(
                        padding: pw.EdgeInsets.only(
                          right: vc < cols - 1 ? 6 : 0,
                        ),
                        child: seatBox(sid),
                      ),
                    );
                  }),
                ),
              ));
            }
          } else {
            final mOrder = List.generate(
              lab.mesas,
              (i) => flipped ? (lab.mesas - 1 - i) : i,
            );
            for (var k = 0; k < mOrder.length; k += 2) {
              final pair = mOrder.sublist(
                k,
                k + 2 > mOrder.length ? mOrder.length : k + 2,
              );
              widgets.add(pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: pair.map((m) {
                    final n = lab.sillas[m];
                    final tCols = n > 4 ? (n / 2).ceil() : n;
                    return pw.Expanded(
                      child: pw.Container(
                        margin: const pw.EdgeInsets.only(right: 8),
                        padding: const pw.EdgeInsets.all(6),
                        decoration: pw.BoxDecoration(
                          color: const PdfColor.fromInt(0xFFF1F5F3),
                          border: pw.Border.all(color: _line),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'Mesa ${m + 1} ($n sillas)',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: _brand,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: List.generate(n, (p) {
                                final vp = flipped ? (n - 1 - p) : p;
                                final idx = m * LabConfig.stride + vp;
                                final sid =
                                    idx < layout.length ? layout[idx] : null;
                                return pw.SizedBox(
                                  width: (350 / tCols).clamp(70, 120),
                                  child: seatBox(sid),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ));
            }
          }

          if (flipped) {
            widgets.add(pw.SizedBox(height: 8));
            widgets.add(board(lab != null
                ? 'MESA DEL DOCENTE · TU UBICACIÓN (VISTA DOCENTE)'
                : 'TABLERO · TU UBICACIÓN (VISTA DOCENTE)'));
          }
          return widgets;
        },
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildGroupsPdf({
    required AppState state,
    required Course course,
    required CourseGroups groups,
    required int period,
  }) async {
    final y = state.currentYear;
    final set = state.settings;
    final studentsById = {for (final s in y.students) s.id: s};
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          _banner(
            title: 'Equipos de trabajo · ${course.name}',
            subtitle:
                '${set.institucion.isEmpty ? "Institución educativa" : set.institucion} · ${groups.teams.length} equipos · Periodo $period',
            rightText: 'Emitido: ${GradeCalculator.todayIso()}',
          ),
          pw.SizedBox(height: 12),
          ...List.generate(groups.teams.length, (ti) {
            final team = groups.teams[ti];
            final col = _teamPdfColors[ti % _teamPdfColors.length];
            final vals = team
                .map((id) => GradeCalculator.finalGrade(
                      y,
                      id,
                      course.id,
                      period,
                      passMark: set.pass,
                      absMin: set.absMin,
                    ))
                .whereType<double>()
                .toList();
            final avg = vals.isEmpty
                ? null
                : vals.reduce((a, b) => a + b) / vals.length;
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFF6F8F7),
                border: pw.Border(
                  left: pw.BorderSide(color: col, width: 4),
                  top: const pw.BorderSide(color: _line),
                  right: const pw.BorderSide(color: _line),
                  bottom: const pw.BorderSide(color: _line),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Equipo ${ti + 1} (${team.length} integrantes)',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          color: col,
                          fontSize: 10.5,
                        ),
                      ),
                      if (avg != null)
                        pw.Text(
                          'Prom. P$period: ${GradeCalculator.formatNote(avg)}',
                          style: const pw.TextStyle(fontSize: 9, color: _muted),
                        ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  ...List.generate(team.length, (si) {
                    final s = studentsById[team[si]];
                    return pw.Text(
                      '${si + 1}. ${s != null ? GradeCalculator.displayName(s, set) : team[si]}',
                      style: const pw.TextStyle(fontSize: 9.5, color: _ink),
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildPlannerPdf({
    required AppState state,
    required String title,
    required List<PlanItem> items,
  }) async {
    final y = state.currentYear;
    final set = state.settings;
    final courseNames = {for (final c in y.courses) c.id: c.name};
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          _banner(
            title: title,
            subtitle:
                '${set.institucion.isEmpty ? "Institución educativa" : set.institucion} · ${items.length} actividad(es)',
            rightText: 'Emitido: ${GradeCalculator.todayIso()}',
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: _line, width: 0.4),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.1),
              1: pw.FlexColumnWidth(1.0),
              2: pw.FlexColumnWidth(1.1),
              3: pw.FlexColumnWidth(2.4),
              4: pw.FlexColumnWidth(2.6),
              5: pw.FlexColumnWidth(0.9),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _brandLight),
                children: [
                  _th('Fecha'),
                  _th('Grupo'),
                  _th('Tipo'),
                  _th('Actividad'),
                  _th('Detalle'),
                  _th('Estado'),
                ],
              ),
              ...items.map((q) => pw.TableRow(children: [
                    _td(q.date.isEmpty ? 'Sin fecha' : q.date),
                    _td(courseNames[q.courseId] ?? 'General', bold: true),
                    _td(q.kind),
                    _td(q.title, bold: true),
                    _td(q.desc),
                    _td(
                      q.done ? 'Hecha' : 'Pendiente',
                      color: q.done ? _brand : _amber,
                    ),
                  ])),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _banner({
    required String title,
    required String subtitle,
    required String rightText,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      color: _brand,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  subtitle,
                  style: const pw.TextStyle(fontSize: 9.5, color: _brandLight),
                ),
              ],
            ),
          ),
          pw.Text(
            rightText,
            textAlign: pw.TextAlign.right,
            style: const pw.TextStyle(fontSize: 8.5, color: _brandLight),
          ),
        ],
      ),
    );
  }

  static pw.Widget _kpiBox(String label, String value, PdfColor valueColor) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        color: _brandLight,
        child: pw.Column(
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: valueColor,
              ),
            ),
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8, color: _muted),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
      child: pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.only(bottom: 3),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 1)),
        ),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 11.5,
            fontWeight: pw.FontWeight.bold,
            color: _brand,
          ),
        ),
      ),
    );
  }

  static pw.Widget _th(String t, {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(
          t,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
      );

  static pw.Widget _td(
    String t, {
    bool bold = false,
    PdfColor color = _ink,
    pw.TextAlign align = pw.TextAlign.left,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(
          t,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color,
          ),
        ),
      );

  static pw.Widget _sigLine(String role, String name) => pw.SizedBox(
        width: 155,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(height: 0.7, color: _muted),
            pw.SizedBox(height: 4),
            pw.Text(
              role,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (name.isNotEmpty)
              pw.Text(
                name,
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
          ],
        ),
      );
}
