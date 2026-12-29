import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import 'grade_calculator.dart';

class _XlsCell {
  final Object? value; // String | num | null
  final int style;

  const _XlsCell(this.value, [this.style = 0]);
}

class _XlsSheet {
  final String name;
  final List<List<_XlsCell>> rows;
  final List<double> colWidths;

  const _XlsSheet({
    required this.name,
    required this.rows,
    this.colWidths = const [],
  });
}

/// Generador nativo de libros Microsoft Excel (`.xlsx` / OOXML) 100 % en Dart puro
/// sin dependencias externas adicionales. Compatible con Excel, LibreOffice y Google Sheets.
class ExcelExportService {
  /// Estilos:
  /// 0 = normal
  /// 1 = cabecera principal (azul índigo con texto blanco en negrita)
  /// 2 = subcabecera suave en negrita
  /// 3 = desempeño superior / aprobado (verde suave)
  /// 4 = desempeño básico / alerta (ámbar suave)
  /// 5 = desempeño bajo / reprobado (rojo suave)
  /// 6 = negrita resumen
  static int _styleForGrade(double? g, AppSettings settings) {
    if (g == null) return 0;
    if (g < settings.pass) return 5;
    final range = settings.scale.maxGrade - settings.pass;
    if (range > 0 && g >= settings.pass + range * 0.65) return 3;
    return 4;
  }

  /// Construye los bytes del archivo `.xlsx` completo con hasta 4 hojas:
  /// 1) Planilla del periodo  2) Resumen Anual  3) Asistencia  4) Criterios (si aplica)
  static Uint8List buildCourseWorkbookBytes({
    required AppState state,
    required Course course,
    required int period,
  }) {
    final y = state.currentYear;
    final cfg = state.settings;
    final students = GradeCalculator.activeStudents(y, course.id, cfg);
    final cats = y.categories[course.id] ?? const <GradeCategory>[];

    // --- Hoja 1: Planilla del periodo ---
    final planillaRows = <List<_XlsCell>>[];
    final actsByCat = <({GradeCategory cat, List<Activity> acts})>[];
    for (final c in cats) {
      actsByCat.add((
        cat: c,
        acts: GradeCalculator.activitiesFor(y, course.id, period, catId: c.id),
      ));
    }

    planillaRows.add([
      _XlsCell(
        '${cfg.institucion.isNotEmpty ? "${cfg.institucion} · " : ""}${course.name}${course.subject.isNotEmpty ? " (${course.subject})" : ""} · Periodo $period · Año ${state.year}',
        2,
      ),
    ]);

    final header1 = <_XlsCell>[
      const _XlsCell('Estudiante', 1),
    ];
    for (final g in actsByCat) {
      for (final a in g.acts) {
        header1.add(_XlsCell(
          a.isCount ? '${a.name} (/${a.targetCount})' : a.name,
          1,
        ));
      }
      header1.add(_XlsCell('${g.cat.name} (${g.cat.pct}%)', 1));
    }
    header1.add(_XlsCell('Def. P$period', 1));
    if (cfg.scale.enabled) header1.add(const _XlsCell('Desempeño', 1));
    header1.add(const _XlsCell('Comentarios', 1));
    planillaRows.add(header1);

    for (final s in students) {
      final row = <_XlsCell>[
        _XlsCell(GradeCalculator.displayName(s, cfg), 0),
      ];
      for (final g in actsByCat) {
        for (final a in g.acts) {
          final eff = GradeCalculator.effectiveGrade(
            y,
            a,
            s.id,
            absMin: cfg.absMin,
          );
          if (eff.kind == 'ex') {
            row.add(const _XlsCell('EX', 2));
          } else if (eff.value != null) {
            final cnt = a.isCount ? y.activityCounts['${a.id}|${s.id}'] : null;
            if (cnt != null) {
              row.add(_XlsCell(
                '${GradeCalculator.formatNote(eff.value)} ($cnt/${a.targetCount})',
                _styleForGrade(eff.value, cfg),
              ));
            } else {
              row.add(_XlsCell(eff.value, _styleForGrade(eff.value, cfg)));
            }
          } else {
            row.add(const _XlsCell('', 0));
          }
        }
        final catAvg = GradeCalculator.categoryAverage(
          y,
          s.id,
          course.id,
          g.cat.id,
          period,
          absMin: cfg.absMin,
        );
        row.add(_XlsCell(
          catAvg == null ? '' : (catAvg * 10).round() / 10.0,
          catAvg == null ? 0 : 6,
        ));
      }
      final defInfo = GradeCalculator.finalGradeInfo(
        y,
        s.id,
        course.id,
        period,
        passMark: cfg.pass,
        absMin: cfg.absMin,
      );
      final defStyle = _styleForGrade(defInfo.value, cfg);
      row.add(_XlsCell(
        defInfo.value == null ? '' : (defInfo.value! * 10).round() / 10.0,
        defStyle,
      ));
      if (cfg.scale.enabled) {
        final lvl = GradeCalculator.levelForGrade(defInfo.value, cfg.scale);
        row.add(_XlsCell(lvl?.label ?? '', defStyle));
      }
      row.add(_XlsCell(
        y.periodComments['${course.id}|$period|${s.id}'] ?? '',
        0,
      ));
      planillaRows.add(row);
    }

    // --- Hoja 2: Resumen Anual (P1..Pn) ---
    final nper = cfg.nper.clamp(1, 6);
    final annualRows = <List<_XlsCell>>[
      [
        const _XlsCell('Estudiante', 1),
        for (var p = 1; p <= nper; p++) _XlsCell('P$p', 1),
        const _XlsCell('Promedio anual', 1),
        if (cfg.scale.enabled) const _XlsCell('Nivel anual', 1),
        const _XlsCell('Estado', 1),
      ],
    ];
    for (final s in students) {
      final evo = GradeCalculator.studentPeriodEvolution(y, s.id, course.id, cfg);
      final vals = evo.where((e) => e.grade != null).map((e) => e.grade!).toList();
      final annualAvg = vals.isEmpty
          ? null
          : ((vals.reduce((a, b) => a + b) / vals.length) * 10).round() / 10.0;
      final lvl = GradeCalculator.levelForGrade(annualAvg, cfg.scale);
      final row = <_XlsCell>[
        _XlsCell(GradeCalculator.displayName(s, cfg), 0),
        ...evo.map((e) => _XlsCell(
              e.grade ?? '',
              _styleForGrade(e.grade, cfg),
            )),
        _XlsCell(annualAvg ?? '', _styleForGrade(annualAvg, cfg)),
        if (cfg.scale.enabled)
          _XlsCell(lvl?.label ?? '', _styleForGrade(annualAvg, cfg)),
        _XlsCell(
          annualAvg == null
              ? 'Sin notas'
              : (annualAvg >= cfg.pass ? 'Aprobado' : 'En riesgo'),
          annualAvg == null ? 0 : (annualAvg >= cfg.pass ? 3 : 5),
        ),
      ];
      annualRows.add(row);
    }

    // --- Hoja 3: Asistencia del periodo ---
    final dates = GradeCalculator.attendanceDatesForPeriod(y, course.id, period, cfg);
    final attRows = <List<_XlsCell>>[
      [
        const _XlsCell('Estudiante', 1),
        ...dates.map((d) => _XlsCell(d.length >= 10 ? d.substring(5) : d, 1)),
        const _XlsCell('Presentes', 1),
        const _XlsCell('Ausentes', 1),
        const _XlsCell('Retardos', 1),
        const _XlsCell('Evasiones', 1),
        const _XlsCell('Excusas', 1),
        const _XlsCell('Uniforme', 1),
      ],
    ];
    for (final s in students) {
      final sum =
          GradeCalculator.studentAttendancePeriod(y, s.id, course.id, period, cfg);
      attRows.add([
        _XlsCell(GradeCalculator.displayName(s, cfg), 0),
        ...dates.map((dt) {
          final e = y.att[course.id]?[dt]?[s.id];
          if (e == null || e.status == null) return const _XlsCell('', 0);
          final code =
              (e.status == 'A' && e.excuse != null && e.excuse!.isNotEmpty)
                  ? 'J'
                  : e.status!;
          final st = code == 'P'
              ? 3
              : (code == 'R' || code == 'J' ? 4 : 5);
          return _XlsCell(code, st);
        }),
        _XlsCell(sum.present, 3),
        _XlsCell(sum.absent, sum.absent >= cfg.umbral ? 5 : 0),
        _XlsCell(sum.late, sum.late > 0 ? 4 : 0),
        _XlsCell(sum.skipped, sum.skipped > 0 ? 5 : 0),
        _XlsCell(sum.excused, 0),
        _XlsCell(sum.uniformIssues, sum.uniformIssues > 0 ? 4 : 0),
      ]);
    }

    final sheets = <_XlsSheet>[
      _XlsSheet(
        name: 'Planilla P$period',
        rows: planillaRows,
        colWidths: [28, ...List.filled(header1.length - 1, 13), 30],
      ),
      _XlsSheet(
        name: 'Resumen Anual',
        rows: annualRows,
        colWidths: [28, ...List.filled(nper + 3, 14)],
      ),
      _XlsSheet(
        name: 'Asistencia P$period',
        rows: attRows,
        colWidths: [28, ...List.filled(dates.length, 9), 11, 11, 11, 11, 11, 11],
      ),
    ];

    // --- Hoja 4 (opcional): Criterios / competencias si el curso usa etiquetas ---
    final usedCritIds = <String>{};
    for (final a in y.activities) {
      if (a.courseId == course.id && a.period == period) {
        usedCritIds.addAll(a.criteriaIds);
      }
    }
    final activeCriteria =
        state.criteria.where((c) => usedCritIds.contains(c.id)).toList();
    if (activeCriteria.isNotEmpty) {
      final critRows = <List<_XlsCell>>[
        [
          const _XlsCell('Estudiante', 1),
          ...activeCriteria.map((c) => _XlsCell('${c.code} · ${c.name}', 1)),
        ],
      ];
      for (final s in students) {
        final avgs = GradeCalculator.studentCriteriaAverages(
          y,
          activeCriteria,
          s.id,
          course.id,
          period,
          absMin: cfg.absMin,
        );
        final byId = {for (final r in avgs) r.criterion.id: r.average};
        critRows.add([
          _XlsCell(GradeCalculator.displayName(s, cfg), 0),
          ...activeCriteria.map((c) {
            final v = byId[c.id];
            return _XlsCell(v ?? '', _styleForGrade(v, cfg));
          }),
        ]);
      }
      sheets.add(_XlsSheet(
        name: 'Criterios P$period',
        rows: critRows,
        colWidths: [28, ...List.filled(activeCriteria.length, 20)],
      ));
    }

    return _encodeXlsx(sheets);
  }

  /// Guarda o comparte el archivo `.xlsx` en Android, Windows, Linux o macOS.
  static Future<String> exportCourseWorkbook({
    required AppState state,
    required Course course,
    required int period,
  }) async {
    final bytes = buildCourseWorkbookBytes(
      state: state,
      course: course,
      period: period,
    );
    final safeCourse = course.name
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final fileName =
        'Cuaderno_${safeCourse}_P${period}_${state.year}.xlsx';

    if (Platform.isAndroid || Platform.isIOS) {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/$fileName');
      await f.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(f.path)],
        subject: 'Planilla Excel ${course.name} P$period',
      );
      return f.path;
    }

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        final loc = await fs.getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: const [
            fs.XTypeGroup(label: 'Libro de Excel', extensions: ['xlsx']),
          ],
        );
        if (loc != null && loc.path.isNotEmpty) {
          final target = loc.path.toLowerCase().endsWith('.xlsx')
              ? loc.path
              : '${loc.path}.xlsx';
          final f = File(target);
          await f.writeAsBytes(bytes, flush: true);
          return f.path;
        }
      } catch (_) {}
    }

    final docs = await getApplicationDocumentsDirectory();
    final outDir =
        Directory('${docs.path}${Platform.pathSeparator}CuadernoDocente');
    if (!await outDir.exists()) await outDir.create(recursive: true);
    final f = File('${outDir.path}${Platform.pathSeparator}$fileName');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  // ==================== EMPAQUETADOR OOXML + ZIP PURO ====================

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _colRef(int colIdx) {
    var n = colIdx + 1;
    final sb = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      sb.writeCharCode(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return sb.toString().split('').reversed.join();
  }

  static String _safeSheetName(String raw, int idx) {
    var clean = raw.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    if (clean.isEmpty) clean = 'Hoja$idx';
    if (clean.length > 31) clean = clean.substring(0, 31);
    return clean;
  }

  static String _buildSheetXml(_XlsSheet sheet) {
    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
    if (sheet.colWidths.isNotEmpty) {
      sb.write('<cols>');
      for (var i = 0; i < sheet.colWidths.length; i++) {
        final w = sheet.colWidths[i].toStringAsFixed(1);
        sb.write(
            '<col min="${i + 1}" max="${i + 1}" width="$w" customWidth="1"/>');
      }
      sb.write('</cols>');
    }
    sb.write('<sheetData>');
    for (var r = 0; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      sb.write('<row r="${r + 1}">');
      for (var c = 0; c < row.length; c++) {
        final cell = row[c];
        final ref = '${_colRef(c)}${r + 1}';
        final sAttr = cell.style > 0 ? ' s="${cell.style}"' : '';
        final v = cell.value;
        if (v == null) continue;
        if (v is num) {
          sb.write('<c r="$ref"$sAttr><v>$v</v></c>');
        } else {
          final str = v.toString();
          if (str.isEmpty && cell.style == 0) continue;
          sb.write(
              '<c r="$ref"$sAttr t="inlineStr"><is><t>${_xmlEsc(str)}</t></is></c>');
        }
      }
      sb.write('</row>');
    }
    sb.write('</sheetData></worksheet>');
    return sb.toString();
  }

  static Uint8List _encodeXlsx(List<_XlsSheet> sheets) {
    final files = <String, Uint8List>{};
    final sheetOverrides = StringBuffer();
    final sheetDefs = StringBuffer();
    final sheetRels = StringBuffer();

    for (var i = 0; i < sheets.length; i++) {
      final idx = i + 1;
      final safeName = _xmlEsc(_safeSheetName(sheets[i].name, idx));
      sheetOverrides.write(
          '<Override PartName="/xl/worksheets/sheet$idx.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
      sheetDefs.write(
          '<sheet name="$safeName" sheetId="$idx" r:id="rId$idx"/>');
      sheetRels.write(
          '<Relationship Id="rId$idx" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$idx.xml"/>');
      files['xl/worksheets/sheet$idx.xml'] =
          Uint8List.fromList(utf8.encode(_buildSheetXml(sheets[i])));
    }

    final stylesRid = sheets.length + 1;
    files['[Content_Types].xml'] = Uint8List.fromList(utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '$sheetOverrides'
      '</Types>',
    ));

    files['_rels/.rels'] = Uint8List.fromList(utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>',
    ));

    files['xl/workbook.xml'] = Uint8List.fromList(utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets>$sheetDefs</sheets>'
      '</workbook>',
    ));

    files['xl/_rels/workbook.xml.rels'] = Uint8List.fromList(utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '$sheetRels'
      '<Relationship Id="rId$stylesRid" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>',
    ));

    files['xl/styles.xml'] = Uint8List.fromList(utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="5">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FF1E293B"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FF0B6B55"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFA12A2A"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="7">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FF1F4E8C"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFE2E8F0"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFD1FAE5"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFFEF3C7"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFFEE2E2"/></patternFill></fill>'
      '</fills>'
      '<borders count="2">'
      '<border><left/><right/><top/><bottom/><diagonal/></border>'
      '<border>'
      '<left style="thin"><color rgb="FFCBD5E1"/></left>'
      '<right style="thin"><color rgb="FFCBD5E1"/></right>'
      '<top style="thin"><color rgb="FFCBD5E1"/></top>'
      '<bottom style="thin"><color rgb="FFCBD5E1"/></bottom>'
      '<diagonal/>'
      '</border>'
      '</borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="7">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
      '<xf numFmtId="0" fontId="2" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
      '<xf numFmtId="0" fontId="3" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
      '<xf numFmtId="0" fontId="2" fillId="5" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
      '<xf numFmtId="0" fontId="4" fillId="6" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
      '<xf numFmtId="0" fontId="2" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1"/>'
      '</cellXfs>'
      '</styleSheet>',
    ));

    return _buildZip(files);
  }

  static final List<int> _crcTable = () {
    final table = List<int>.filled(256, 0);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[i] = c;
    }
    return table;
  }();

  static int _crc32(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (final b in data) {
      crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static Uint8List _buildZip(Map<String, Uint8List> files) {
    final out = BytesBuilder(copy: false);
    final central = BytesBuilder(copy: false);
    final deflate = ZLibCodec(raw: true);

    void u16(BytesBuilder b, int v) {
      b.addByte(v & 0xFF);
      b.addByte((v >> 8) & 0xFF);
    }

    void u32(BytesBuilder b, int v) {
      b.addByte(v & 0xFF);
      b.addByte((v >> 8) & 0xFF);
      b.addByte((v >> 16) & 0xFF);
      b.addByte((v >> 24) & 0xFF);
    }

    var count = 0;
    files.forEach((name, data) {
      final nameBytes = utf8.encode(name);
      final compressed = deflate.encode(data);
      final crc = _crc32(data);
      final offset = out.length;

      // Local file header
      u32(out, 0x04034b50);
      u16(out, 20); // version needed
      u16(out, 0x0800); // UTF-8 flag
      u16(out, 8); // deflate
      u16(out, 0); // mod time
      u16(out, 0); // mod date
      u32(out, crc);
      u32(out, compressed.length);
      u32(out, data.length);
      u16(out, nameBytes.length);
      u16(out, 0); // extra len
      out.add(nameBytes);
      out.add(compressed);

      // Central directory header
      u32(central, 0x02014b50);
      u16(central, 20);
      u16(central, 20);
      u16(central, 0x0800);
      u16(central, 8);
      u16(central, 0);
      u16(central, 0);
      u32(central, crc);
      u32(central, compressed.length);
      u32(central, data.length);
      u16(central, nameBytes.length);
      u16(central, 0);
      u16(central, 0);
      u16(central, 0);
      u16(central, 0);
      u32(central, 0);
      u32(central, offset);
      central.add(nameBytes);
      count++;
    });

    final centralOffset = out.length;
    final centralBytes = central.takeBytes();
    out.add(centralBytes);

    // End of central directory
    u32(out, 0x06054b50);
    u16(out, 0);
    u16(out, 0);
    u16(out, count);
    u16(out, count);
    u32(out, centralBytes.length);
    u32(out, centralOffset);
    u16(out, 0);

    return out.takeBytes();
  }
}
