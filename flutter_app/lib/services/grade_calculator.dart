import 'dart:math';
import '../models/models.dart';

class AttendanceSummary {
  final int present;
  final int absent;
  final int late;
  final int skipped;
  final int excused;
  final int unmarked;
  final int uniformIssues;

  const AttendanceSummary({
    this.present = 0,
    this.absent = 0,
    this.late = 0,
    this.skipped = 0,
    this.excused = 0,
    this.unmarked = 0,
    this.uniformIssues = 0,
  });

  int get recorded => present + absent + late + skipped;
}

class AbsentStatus {
  final bool isAbsent;
  final String? source; // 'manual' | 'auto' | null

  const AbsentStatus(this.isAbsent, [this.source]);
}

class ExemptionStatus {
  final bool isExempt;
  final String? source; // 'manual' | 'ing' | 'att'
  final String reason;
  final String note;

  const ExemptionStatus({
    required this.isExempt,
    this.source,
    this.reason = '',
    this.note = '',
  });
}

class EffectiveGrade {
  final double? value;
  final String? kind; // 'ex' | 'g' | 'min' | null
  final ExemptionStatus? exemption;

  const EffectiveGrade({this.value, this.kind, this.exemption});
}

class FinalGradeResult {
  final double? value;
  final double? base;
  final bool recovered;
  final Recovery? recovery;

  const FinalGradeResult({
    this.value,
    this.base,
    this.recovered = false,
    this.recovery,
  });
}

class GradeCalculator {
  static const _particles = {
    'de', 'del', 'la', 'las', 'los', 'y', 'e', 'san', 'santa',
    'da', 'das', 'do', 'dos', 'di', 'van', 'von',
  };

  static const Map<String, String> exemptionLabels = {
    'med': 'Incapacidad médica',
    'just': 'Ausencia justificada',
    'tarde': 'Ingresó después del registro',
    'otro': 'Otro motivo',
  };

  static String todayIso([DateTime? now]) {
    final d = now ?? DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static String formatNote(double? n) {
    if (n == null) return '–';
    return n.toStringAsFixed(1).replaceAll('.', ',');
  }

  static double? parseNote(String raw, {double min = 1.0, double max = 5.0}) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final v = double.tryParse(cleaned);
    if (v == null || v < min || v > max) return null;
    return (v * 10).round() / 10.0;
  }

  /// Convierte un conteo de sellos/entregas (`done / target`) a nota numérica
  /// proporcional a la escala configurada, redondeada a 1 decimal.
  static double countToGrade(int done, int target, PerformanceScale scale) {
    final safeTarget = target <= 0 ? 1 : target;
    final clamped = done.clamp(0, safeTarget);
    final raw = scale.minGrade +
        (clamped / safeTarget) * (scale.maxGrade - scale.minGrade);
    return (raw * 10).round() / 10.0;
  }

  /// Calcula el promedio alcanzado por un estudiante en cada criterio/competencia
  /// evaluado durante el periodo (o en todo el año si `period == 0`).
  static List<({EvalCriterion criterion, double average, int count})>
      studentCriteriaAverages(
    YearData y,
    List<EvalCriterion> catalog,
    String studentId,
    String courseId,
    int period, {
    double absMin = 1.0,
  }) {
    if (catalog.isEmpty) return const [];
    final byId = {for (final c in catalog) c.id: c};
    final sums = <String, double>{};
    final counts = <String, int>{};
    for (final a in y.activities) {
      if (a.courseId != courseId) continue;
      if (period > 0 && a.period != period) continue;
      if (a.criteriaIds.isEmpty) continue;
      final ef = effectiveGrade(y, a, studentId, absMin: absMin);
      if (ef.value == null) continue;
      for (final cid in a.criteriaIds) {
        if (!byId.containsKey(cid)) continue;
        sums[cid] = (sums[cid] ?? 0.0) + ef.value!;
        counts[cid] = (counts[cid] ?? 0) + 1;
      }
    }
    final out = <({EvalCriterion criterion, double average, int count})>[];
    for (final cr in catalog) {
      final cnt = counts[cr.id] ?? 0;
      if (cnt > 0) {
        out.add((
          criterion: cr,
          average: ((sums[cr.id]! / cnt) * 10).round() / 10.0,
          count: cnt,
        ));
      }
    }
    return out;
  }

  /// Evolución de la nota definitiva de un estudiante entre todos los periodos `P1..Pn`.
  static List<({int period, double? grade})> studentPeriodEvolution(
    YearData y,
    String studentId,
    String courseId,
    AppSettings settings,
  ) {
    final n = settings.nper.clamp(1, 6);
    return List.generate(n, (i) {
      final p = i + 1;
      final g = finalGrade(
        y,
        studentId,
        courseId,
        p,
        passMark: settings.pass,
        absMin: settings.absMin,
      );
      return (period: p, grade: g);
    });
  }

  /// Evolución del promedio general de un curso entre todos los periodos `P1..Pn`.
  static List<({int period, double? average})> coursePeriodEvolution(
    YearData y,
    String courseId,
    AppSettings settings,
  ) {
    final n = settings.nper.clamp(1, 6);
    final stus = activeStudents(y, courseId, settings);
    return List.generate(n, (i) {
      final p = i + 1;
      final vals = <double>[];
      for (final s in stus) {
        final g = finalGrade(
          y,
          s.id,
          courseId,
          p,
          passMark: settings.pass,
          absMin: settings.absMin,
        );
        if (g != null) vals.add(g);
      }
      final avg = vals.isEmpty
          ? null
          : ((vals.reduce((a, b) => a + b) / vals.length) * 10).round() / 10.0;
      return (period: p, average: avg);
    });
  }

  /// Busca si una fecha ISO (`YYYY-MM-DD`) está marcada como festivo o día inhábil.
  static HolidayEntry? holidayForDate(YearData y, String iso) {
    for (final h in y.holidays) {
      if (h.date == iso) return h;
    }
    return null;
  }

  /// Genera la lista estándar de festivos nacionales de Colombia (incluyendo
  /// Semana Santa y traslados Ley Emiliani) para un año dado.
  static List<HolidayEntry> colombianHolidays(int year) {
    DateTime nextMonday(DateTime d) {
      if (d.weekday == DateTime.monday) return d;
      return d.add(Duration(days: (DateTime.monday - d.weekday + 7) % 7));
    }

    // Algoritmo gregoriano (Meeus/Jones/Butcher) para Domingo de Pascua.
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    final easter = DateTime(year, month, day);

    String fmt(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

    final list = <HolidayEntry>[
      HolidayEntry(date: fmt(DateTime(year, 1, 1)), name: 'Año Nuevo'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 1, 6))), name: 'Reyes Magos'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 3, 19))), name: 'San José'),
      HolidayEntry(date: fmt(easter.subtract(const Duration(days: 3))), name: 'Jueves Santo'),
      HolidayEntry(date: fmt(easter.subtract(const Duration(days: 2))), name: 'Viernes Santo'),
      HolidayEntry(date: fmt(DateTime(year, 5, 1)), name: 'Día del Trabajo'),
      HolidayEntry(date: fmt(nextMonday(easter.add(const Duration(days: 39)))), name: 'Ascensión del Señor'),
      HolidayEntry(date: fmt(nextMonday(easter.add(const Duration(days: 60)))), name: 'Corpus Christi'),
      HolidayEntry(date: fmt(nextMonday(easter.add(const Duration(days: 68)))), name: 'Sagrado Corazón'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 6, 29))), name: 'San Pedro y San Pablo'),
      HolidayEntry(date: fmt(DateTime(year, 7, 20)), name: 'Independencia de Colombia'),
      HolidayEntry(date: fmt(DateTime(year, 8, 7)), name: 'Batalla de Boyacá'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 8, 15))), name: 'Asunción de la Virgen'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 10, 12))), name: 'Día de la Raza'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 11, 1))), name: 'Todos los Santos'),
      HolidayEntry(date: fmt(nextMonday(DateTime(year, 11, 11))), name: 'Independencia de Cartagena'),
      HolidayEntry(date: fmt(DateTime(year, 12, 8)), name: 'Inmaculada Concepción'),
      HolidayEntry(date: fmt(DateTime(year, 12, 25)), name: 'Navidad'),
    ];
    list.sort((x, y) => x.date.compareTo(y.date));
    return list;
  }

  /// Devuelve el nivel de desempeño (SIEE / escala institucional) para una nota.
  static ScaleLevel? levelForGrade(double? note, PerformanceScale scale) {
    if (note == null || !scale.enabled || scale.levels.isEmpty) return null;
    final sorted = List<ScaleLevel>.from(scale.levels)
      ..sort((a, b) => b.minScore.compareTo(a.minScore));
    for (final lvl in sorted) {
      if (note + 1e-6 >= lvl.minScore) return lvl;
    }
    return sorted.last;
  }

  /// Distribución de estudiantes por nivel de desempeño en un curso y periodo.
  static List<({ScaleLevel level, int count})> scaleDistribution(
    YearData y,
    String courseId,
    int period,
    AppSettings settings,
  ) {
    final scale = settings.scale;
    if (!scale.enabled || scale.levels.isEmpty) return const [];
    final sorted = List<ScaleLevel>.from(scale.levels)
      ..sort((a, b) => b.minScore.compareTo(a.minScore));
    final counts = {for (final l in sorted) l.label: 0};
    for (final s in activeStudents(y, courseId)) {
      final def = finalGrade(
        y,
        s.id,
        courseId,
        period,
        passMark: settings.pass,
        absMin: settings.absMin,
      );
      final lvl = levelForGrade(def, scale);
      if (lvl != null) {
        counts[lvl.label] = (counts[lvl.label] ?? 0) + 1;
      }
    }
    return sorted.map((l) => (level: l, count: counts[l.label] ?? 0)).toList();
  }

  /// Calcula la nota ponderada de una rúbrica o lista de cotejo según los niveles seleccionados.
  static double? scoreRubric(
    Rubric rubric,
    Map<String, String> selections, {
    double minGrade = 1.0,
    double maxGrade = 5.0,
  }) {
    double numSum = 0;
    double denSum = 0;
    for (final c in rubric.criteria) {
      final selId = selections[c.id];
      if (selId == null) continue;
      final matches = c.levels.where((l) => l.id == selId);
      if (matches.isEmpty) continue;
      final w = c.weight > 0 ? c.weight.toDouble() : 1.0;
      numSum += matches.first.points * w;
      denSum += w;
    }
    if (denSum == 0) return null;
    final raw = (numSum / denSum).clamp(minGrade, maxGrade);
    return (raw * 10).round() / 10.0;
  }

  /// Genera retroalimentación legible de una evaluación con rúbrica lista para enviar al acudiente.
  static String formatRubricFeedback(
    Rubric rubric,
    RubricEval eval, {
    String? studentName,
    String? activityName,
    PerformanceScale? scale,
  }) {
    final buf = StringBuffer();
    if (activityName != null && activityName.isNotEmpty) {
      buf.writeln('Actividad: $activityName');
    }
    if (studentName != null && studentName.isNotEmpty) {
      buf.writeln('Estudiante: $studentName');
    }
    final lvl = scale != null ? levelForGrade(eval.score, scale) : null;
    buf.writeln(
      'Nota (${rubric.name}): ${formatNote(eval.score)}${lvl != null ? " — ${lvl.label}" : ""}',
    );
    buf.writeln('Desglose:');
    for (final c in rubric.criteria) {
      final selId = eval.selections[c.id];
      final matches = selId == null
          ? const <RubricLevel>[]
          : c.levels.where((l) => l.id == selId);
      if (matches.isNotEmpty) {
        final lv = matches.first;
        buf.writeln('• ${c.name}: ${lv.label} (${formatNote(lv.points)})');
      }
    }
    if (eval.note.trim().isNotEmpty) {
      buf.writeln('Observación: ${eval.note.trim()}');
    }
    return buf.toString().trim();
  }

  static ({String n, String a}) splitName(Student s, AppSettings settings) {
    final full = s.name.trim();
    final ap = s.ap.trim();
    if (ap.isNotEmpty) {
      var n = full;
      final lf = full.toLowerCase();
      final la = ap.toLowerCase();
      if (lf.startsWith(la)) {
        n = full.substring(ap.length).trim();
      } else if (lf.endsWith(la)) {
        n = full.substring(0, full.length - ap.length).trim();
      }
      return (n: n.isEmpty ? full : n, a: ap);
    }
    final words = full.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final units = <String>[];
    var buf = '';
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (_particles.contains(w.toLowerCase()) && i < words.length - 1) {
        buf += '$w ';
      } else {
        units.add('$buf$w');
        buf = '';
      }
    }
    if (units.length < 2) return (n: full, a: '');
    final m = min(settings.nap == 1 ? 1 : 2, units.length - 1);
    if (settings.fmtn == 'an') {
      return (a: units.sublist(0, m).join(' '), n: units.sublist(m).join(' '));
    }
    return (
      n: units.sublist(0, units.length - m).join(' '),
      a: units.sublist(units.length - m).join(' '),
    );
  }

  static String displayName(Student s, AppSettings settings) {
    final p = splitName(s, settings);
    if (p.a.isEmpty) return s.name;
    if (settings.orden == 'apellido') return '${p.a}, ${p.n}';
    return settings.fmtn == 'an' ? '${p.n} ${p.a}' : s.name;
  }

  static String _foldEs(String input) {
    final s = input.toLowerCase();
    final sb = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      switch (s[i]) {
        case 'á':
        case 'à':
        case 'ä':
        case 'â':
          sb.write('a');
          break;
        case 'é':
        case 'è':
        case 'ë':
        case 'ê':
          sb.write('e');
          break;
        case 'í':
        case 'ì':
        case 'ï':
        case 'î':
          sb.write('i');
          break;
        case 'ó':
        case 'ò':
        case 'ö':
        case 'ô':
          sb.write('o');
          break;
        case 'ú':
        case 'ù':
        case 'ü':
        case 'û':
          sb.write('u');
          break;
        case 'ñ':
          sb.write('n\u007f');
          break;
        default:
          sb.write(s[i]);
      }
    }
    return sb.toString();
  }

  static String sortKey(Student s, AppSettings settings) {
    final p = splitName(s, settings);
    if (settings.orden == 'apellido') {
      return _foldEs('${p.a} ${p.n}');
    }
    return _foldEs(p.a.isNotEmpty ? '${p.n} ${p.a}' : s.name);
  }

  static List<Student> studentsFor(
    YearData y,
    String courseId, {
    AppSettings? settings,
    bool includeInactive = false,
  }) {
    final cfg = settings ?? AppSettings();
    final list = y.students
        .where((s) => s.courseId == courseId && (includeInactive || !s.off))
        .toList()
      ..sort((a, b) => sortKey(a, cfg).compareTo(sortKey(b, cfg)));
    return list;
  }

  static List<Student> activeStudents(
    YearData y,
    String courseId, [
    AppSettings? settings,
  ]) =>
      studentsFor(y, courseId, settings: settings, includeInactive: false);

  static int periodOf(String iso, AppSettings settings) {
    if (iso.length < 10) return settings.period;
    final md = iso.substring(5);
    final n = settings.nper.clamp(1, 6);
    var p = 0;
    for (var i = 0; i < n && i < settings.pstart.length; i++) {
      if (md.compareTo(settings.pstart[i]) >= 0) p = i + 1;
    }
    return p == 0 ? n : p;
  }

  static List<Activity> activitiesFor(
    YearData y,
    String courseId,
    int period, {
    String? catId,
  }) {
    return y.activities
        .where((a) =>
            a.courseId == courseId &&
            a.period == period &&
            (catId == null || a.catId == catId))
        .toList();
  }

  static bool absAuto(YearData y, Activity a, String studentId) {
    final entry = y.att[a.courseId]?[a.date]?[studentId];
    return entry != null && (entry.status == 'A' || entry.status == 'E');
  }

  static AbsentStatus absInfo(YearData y, Activity a, String studentId) {
    final k = '${a.id}|$studentId';
    final manual = y.absent[k];
    if (manual == 1) return const AbsentStatus(true, 'manual');
    final auto = absAuto(y, a, studentId);
    if (manual == 0) return const AbsentStatus(false, 'manual');
    return auto ? const AbsentStatus(true, 'auto') : const AbsentStatus(false);
  }

  static ExemptionStatus exInfo(YearData y, Activity a, String studentId) {
    final k = '${a.id}|$studentId';
    final manual = y.exempt[k];
    if (manual != null) {
      return ExemptionStatus(
        isExempt: true,
        source: 'manual',
        reason: manual.reason,
        note: manual.note,
      );
    }
    Student? stu;
    for (final s in y.students) {
      if (s.id == studentId) {
        stu = s;
        break;
      }
    }
    if (stu != null &&
        stu.ing.isNotEmpty &&
        a.date.isNotEmpty &&
        a.date.compareTo(stu.ing) < 0) {
      return const ExemptionStatus(
        isExempt: true,
        source: 'ing',
        reason: 'tarde',
      );
    }
    final entry = y.att[a.courseId]?[a.date]?[studentId];
    if (entry != null &&
        entry.status == 'A' &&
        entry.excuse != null &&
        entry.excuse!.isNotEmpty &&
        y.absent[k] != 0) {
      return ExemptionStatus(
        isExempt: true,
        source: 'att',
        reason: 'just',
        note: entry.excuse!,
      );
    }
    return const ExemptionStatus(isExempt: false);
  }

  static EffectiveGrade effectiveGrade(
    YearData y,
    Activity a,
    String studentId, {
    double absMin = 1.0,
  }) {
    final k = '${a.id}|$studentId';
    final g = y.grades[k];
    final ex = exInfo(y, a, studentId);
    if (ex.isExempt && (ex.source == 'manual' || g == null)) {
      return EffectiveGrade(value: null, kind: 'ex', exemption: ex);
    }
    if (g != null) return EffectiveGrade(value: g, kind: 'g');
    if (absInfo(y, a, studentId).isAbsent) {
      return EffectiveGrade(value: absMin, kind: 'min');
    }
    return const EffectiveGrade();
  }

  static double? categoryAverage(
    YearData y,
    String studentId,
    String courseId,
    String catId,
    int period, {
    double absMin = 1.0,
  }) {
    final acts = activitiesFor(y, courseId, period, catId: catId);
    final values = <double>[];
    for (final a in acts) {
      final ef = effectiveGrade(y, a, studentId, absMin: absMin);
      if (ef.value != null) values.add(ef.value!);
    }
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  static double? baseNote(
    YearData y,
    String studentId,
    String courseId,
    int period, {
    double absMin = 1.0,
  }) {
    final cats = y.categories[courseId] ?? const <GradeCategory>[];
    double weightSum = 0;
    double weightedTotal = 0;
    for (final cat in cats) {
      final avg = categoryAverage(
        y,
        studentId,
        courseId,
        cat.id,
        period,
        absMin: absMin,
      );
      if (avg != null && cat.pct > 0) {
        weightSum += cat.pct;
        weightedTotal += avg * cat.pct;
      }
    }
    if (weightSum <= 0) return null;
    return weightedTotal / weightSum;
  }

  static double applyRecoveryRule(
    double prev,
    double nueva,
    String rule,
    double passMark,
  ) {
    final raw = rule == 'replace'
        ? nueva
        : (rule == 'avg' ? (prev + nueva) / 2.0 : min(nueva, passMark));
    final rounded = (raw * 10).round() / 10.0;
    return max(prev, rounded);
  }

  static FinalGradeResult finalGradeInfo(
    YearData y,
    String studentId,
    String courseId,
    int period, {
    double passMark = 3.0,
    double absMin = 1.0,
  }) {
    final b = baseNote(y, studentId, courseId, period, absMin: absMin);
    if (b == null) return const FinalGradeResult();
    final roundedBase = (b * 10).round() / 10.0;
    Recovery? lastRec;
    for (final r in y.recoveries) {
      if (r.studentId == studentId && r.period == period) lastRec = r;
    }
    if (lastRec != null) {
      final v = applyRecoveryRule(b, lastRec.nueva, lastRec.rule, passMark);
      return FinalGradeResult(
        value: (v * 10).round() / 10.0,
        base: roundedBase,
        recovered: true,
        recovery: lastRec,
      );
    }
    return FinalGradeResult(value: roundedBase, base: roundedBase);
  }

  static double? finalGrade(
    YearData y,
    String studentId,
    String courseId,
    int period, {
    double passMark = 3.0,
    double absMin = 1.0,
  }) =>
      finalGradeInfo(
        y,
        studentId,
        courseId,
        period,
        passMark: passMark,
        absMin: absMin,
      ).value;

  static double? courseAverage(
    YearData y,
    String courseId,
    int period, {
    double passMark = 3.0,
    double absMin = 1.0,
  }) {
    final students = activeStudents(y, courseId);
    final finals = <double>[];
    for (final s in students) {
      final g = finalGrade(
        y,
        s.id,
        courseId,
        period,
        passMark: passMark,
        absMin: absMin,
      );
      if (g != null) finals.add(g);
    }
    if (finals.isEmpty) return null;
    return finals.reduce((a, b) => a + b) / finals.length;
  }

  static List<Student> atRiskStudents(
    YearData y,
    String courseId,
    int period,
    double passMark, {
    double absMin = 1.0,
    AppSettings? settings,
  }) {
    return activeStudents(y, courseId, settings).where((s) {
      final g = finalGrade(
        y,
        s.id,
        courseId,
        period,
        passMark: passMark,
        absMin: absMin,
      );
      return g != null && g < passMark;
    }).toList();
  }

  static AttendanceSummary attendanceForDate(
    YearData y,
    String courseId,
    String dateIso,
  ) {
    final students = activeStudents(y, courseId);
    final day = y.att[courseId]?[dateIso] ?? const {};
    int p = 0, a = 0, r = 0, e = 0, j = 0, u = 0, n = 0;
    for (final s in students) {
      final entry = day[s.id];
      if (entry == null || entry.status == null) {
        n++;
      } else {
        switch (entry.status) {
          case 'P':
            p++;
            break;
          case 'A':
            a++;
            if (entry.excuse != null && entry.excuse!.isNotEmpty) j++;
            break;
          case 'R':
            r++;
            break;
          case 'E':
            e++;
            break;
          default:
            n++;
        }
      }
      if (entry != null && entry.uniform) u++;
    }
    return AttendanceSummary(
      present: p,
      absent: a,
      late: r,
      skipped: e,
      excused: j,
      unmarked: n,
      uniformIssues: u,
    );
  }

  static AttendanceSummary studentAttendancePeriod(
    YearData y,
    String studentId,
    String courseId,
    int period,
    AppSettings settings,
  ) {
    final courseAtt = y.att[courseId] ?? const {};
    int p = 0, a = 0, r = 0, e = 0, j = 0, u = 0;
    courseAtt.forEach((dt, day) {
      if (period > 0 && periodOf(dt, settings) != period) return;
      final entry = day[studentId];
      if (entry == null) return;
      if (entry.status == 'P') p++;
      if (entry.status == 'A') {
        a++;
        if (entry.excuse != null && entry.excuse!.isNotEmpty) j++;
      }
      if (entry.status == 'R') r++;
      if (entry.status == 'E') e++;
      if (entry.uniform) u++;
    });
    return AttendanceSummary(
      present: p,
      absent: a,
      late: r,
      skipped: e,
      excused: j,
      uniformIssues: u,
    );
  }

  static List<String> attendanceDatesForPeriod(
    YearData y,
    String courseId,
    int period,
    AppSettings settings,
  ) {
    final courseAtt = y.att[courseId] ?? const {};
    final dates = courseAtt.keys
        .where((dt) => period == 0 || periodOf(dt, settings) == period)
        .toList()
      ..sort();
    return dates;
  }

  static String notasTsv(
    YearData y,
    String courseId,
    int period,
    AppSettings settings,
  ) {
    final cats = y.categories[courseId] ?? const <GradeCategory>[];
    final students = activeStudents(y, courseId, settings);
    final header = [
      'Estudiante',
      ...cats.map((c) => '${c.name} (${c.pct}%)'),
      'Definitiva P$period',
      if (settings.scale.enabled) 'Desempeño',
      'Comentarios',
    ];
    final rows = [header];
    for (final s in students) {
      final def = finalGradeInfo(
        y,
        s.id,
        courseId,
        period,
        passMark: settings.pass,
        absMin: settings.absMin,
      );
      final lvl = levelForGrade(def.value, settings.scale);
      final comment = (y.periodComments['$courseId|$period|${s.id}'] ?? '')
          .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
          .trim();
      rows.add([
        displayName(s, settings),
        ...cats.map((c) => formatNote(categoryAverage(
              y,
              s.id,
              courseId,
              c.id,
              period,
              absMin: settings.absMin,
            ))),
        formatNote(def.value) + (def.recovered ? ' (R)' : ''),
        if (settings.scale.enabled) lvl?.label ?? '',
        comment,
      ]);
    }
    return rows.map((r) => r.join('\t')).join('\n');
  }

  static String asistenciaTsv(
    YearData y,
    String courseId,
    int period,
    AppSettings settings,
  ) {
    final students = activeStudents(y, courseId, settings);
    final dates = attendanceDatesForPeriod(y, courseId, period, settings);
    final header = ['Estudiante', ...dates, 'P', 'A', 'R', 'E', 'J', 'Unif.'];
    final rows = [header];
    for (final s in students) {
      final sum = studentAttendancePeriod(y, s.id, courseId, period, settings);
      rows.add([
        displayName(s, settings),
        ...dates.map((dt) {
          final e = y.att[courseId]?[dt]?[s.id];
          if (e == null || e.status == null) return '';
          if (e.status == 'A' && e.excuse != null && e.excuse!.isNotEmpty) {
            return 'J';
          }
          return e.status!;
        }),
        '${sum.present}',
        '${sum.absent}',
        '${sum.late}',
        '${sum.skipped}',
        '${sum.excused}',
        '${sum.uniformIssues}',
      ]);
    }
    return rows.map((r) => r.join('\t')).join('\n');
  }

  /// Genera equipos de trabajo usando reparto aleatorio, equilibrado (serpentina)
  /// o por puestos actuales en el plano.
  static List<List<String>> buildTeams({
    required YearData yearData,
    required String courseId,
    required int period,
    required List<Student> pool,
    required String mode, // 'size' | 'count'
    required int value,
    required String strategy, // 'rand' | 'bal' | 'near'
    double passMark = 3.0,
    double absMin = 1.0,
    List<String?>? currentLayout,
    Random? random,
  }) {
    if (pool.isEmpty) return [];
    final rng = random ?? Random();
    final safeN = value.clamp(2, 12);
    final teamCount = mode == 'count'
        ? safeN.clamp(1, pool.length)
        : (pool.length / safeN).ceil().clamp(1, pool.length);

    final teams = List.generate(teamCount, (_) => <String>[]);

    if (strategy == 'near' && currentLayout != null) {
      final pos = <String, int>{};
      for (var i = 0; i < currentLayout.length; i++) {
        final sid = currentLayout[i];
        if (sid != null) pos[sid] = i;
      }
      final ordered = List<Student>.from(pool)
        ..sort((a, b) => (pos[a.id] ?? 9999).compareTo(pos[b.id] ?? 9999));
      final base = ordered.length ~/ teamCount;
      final rem = ordered.length % teamCount;
      var cursor = 0;
      for (var t = 0; t < teamCount; t++) {
        final sz = base + (t < rem ? 1 : 0);
        teams[t] = ordered.sublist(cursor, cursor + sz).map((s) => s.id).toList();
        cursor += sz;
      }
    } else if (strategy == 'bal') {
      final scored = pool
          .map((s) => (
                id: s.id,
                grade: finalGrade(
                  yearData,
                  s.id,
                  courseId,
                  period,
                  passMark: passMark,
                  absMin: absMin,
                ),
                tie: rng.nextDouble(),
              ))
          .toList()
        ..sort((a, b) {
          if (a.grade == null && b.grade == null) return a.tie.compareTo(b.tie);
          if (a.grade == null) return 1;
          if (b.grade == null) return -1;
          final cmp = b.grade!.compareTo(a.grade!);
          return cmp != 0 ? cmp : a.tie.compareTo(b.tie);
        });
      for (var i = 0; i < scored.length; i++) {
        final cycle = i ~/ teamCount;
        final rem = i % teamCount;
        final ti = cycle.isEven ? rem : (teamCount - 1 - rem);
        teams[ti].add(scored[i].id);
      }
    } else {
      final ids = pool.map((s) => s.id).toList()..shuffle(rng);
      for (var i = 0; i < ids.length; i++) {
        teams[i % teamCount].add(ids[i]);
      }
    }

    return teams.where((t) => t.isNotEmpty).toList();
  }

  /// Genera un equipo por cada mesa ocupada del laboratorio.
  static List<List<String>> buildLabTableTeams({
    required LabConfig lab,
    required List<String?> labLayout,
    required List<Student> pool,
  }) {
    final allowed = pool.map((s) => s.id).toSet();
    final teams = <List<String>>[];
    final used = <String>{};
    for (var m = 0; m < lab.mesas; m++) {
      final row = <String>[];
      for (var p = 0; p < lab.sillas[m]; p++) {
        final idx = m * LabConfig.stride + p;
        if (idx < labLayout.length) {
          final sid = labLayout[idx];
          if (sid != null && allowed.contains(sid) && !used.contains(sid)) {
            row.add(sid);
            used.add(sid);
          }
        }
      }
      if (row.isNotEmpty) teams.add(row);
    }
    final rest =
        pool.map((s) => s.id).where((id) => !used.contains(id)).toList();
    if (rest.isNotEmpty) teams.add(rest);
    return teams;
  }
}
