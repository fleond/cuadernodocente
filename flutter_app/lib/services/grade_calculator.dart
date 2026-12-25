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
}

class GradeCalculator {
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

  static double? parseNote(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final v = double.tryParse(cleaned);
    if (v == null || v < 1.0 || v > 5.0) return null;
    return (v * 10).round() / 10.0;
  }

  static List<Student> activeStudents(YearData y, String courseId) {
    final list = y.students
        .where((s) => s.courseId == courseId && !s.off)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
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

  static double? categoryAverage(
    YearData y,
    String studentId,
    String courseId,
    String catId,
    int period,
  ) {
    final acts = activitiesFor(y, courseId, period, catId: catId);
    final values = <double>[];
    for (final a in acts) {
      final g = y.grades['${a.id}|$studentId'];
      if (g != null) values.add(g);
    }
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  static double? finalGrade(
    YearData y,
    String studentId,
    String courseId,
    int period,
  ) {
    final cats = y.categories[courseId] ?? const <GradeCategory>[];
    double weightSum = 0;
    double weightedTotal = 0;
    for (final cat in cats) {
      final avg = categoryAverage(y, studentId, courseId, cat.id, period);
      if (avg != null && cat.pct > 0) {
        weightSum += cat.pct;
        weightedTotal += avg * cat.pct;
      }
    }
    if (weightSum <= 0) return null;
    return (weightedTotal / weightSum * 10).round() / 10.0;
  }

  static double? courseAverage(YearData y, String courseId, int period) {
    final students = activeStudents(y, courseId);
    final finals = <double>[];
    for (final s in students) {
      final g = finalGrade(y, s.id, courseId, period);
      if (g != null) finals.add(g);
    }
    if (finals.isEmpty) return null;
    return finals.reduce((a, b) => a + b) / finals.length;
  }

  static List<Student> atRiskStudents(
    YearData y,
    String courseId,
    int period,
    double passMark,
  ) {
    return activeStudents(y, courseId).where((s) {
      final g = finalGrade(y, s.id, courseId, period);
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
                grade: finalGrade(yearData, s.id, courseId, period),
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
}
