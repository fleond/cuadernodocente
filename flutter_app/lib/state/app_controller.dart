import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';

class AppController extends ChangeNotifier {
  static const _storageKey = 'cuaderno_flutter_state_v1';

  AppState state = buildDemoState();
  String? selectedCourseId;
  int period = 4;
  String selectedDate = GradeCalculator.todayIso();
  String? selectedCatId;
  String? selectedActId;
  bool loaded = false;

  AppController() {
    _syncSelection();
  }

  YearData get yearData => state.currentYear;

  Course? get currentCourse {
    if (yearData.courses.isEmpty) return null;
    return yearData.courses.firstWhere(
      (c) => c.id == selectedCourseId,
      orElse: () => yearData.courses.first,
    );
  }

  List<Student> get currentStudents {
    final c = currentCourse;
    if (c == null) return const [];
    return GradeCalculator.activeStudents(yearData, c.id);
  }

  List<GradeCategory> get currentCategories {
    final c = currentCourse;
    if (c == null) return const [];
    return yearData.categories[c.id] ?? const [];
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          state = AppState.fromBackupJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {
      // Mantiene datos de ejemplo si es la primera apertura o lectura inválida.
    }
    period = state.settings.period.clamp(1, state.settings.nper);
    _syncSelection();
    loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  void _syncSelection() {
    if (yearData.courses.isEmpty) {
      selectedCourseId = null;
      selectedCatId = null;
      selectedActId = null;
      return;
    }
    if (selectedCourseId == null ||
        !yearData.courses.any((c) => c.id == selectedCourseId)) {
      selectedCourseId = yearData.courses.first.id;
    }
    final cats = currentCategories;
    if (cats.isNotEmpty &&
        (selectedCatId == null || !cats.any((k) => k.id == selectedCatId))) {
      selectedCatId = cats.first.id;
    } else if (cats.isEmpty) {
      selectedCatId = null;
    }
    final acts = selectedCatId != null
        ? GradeCalculator.activitiesFor(
            yearData,
            selectedCourseId!,
            period,
            catId: selectedCatId,
          )
        : const <Activity>[];
    if (acts.isNotEmpty &&
        (selectedActId == null || !acts.any((a) => a.id == selectedActId))) {
      selectedActId = acts.first.id;
    } else if (acts.isEmpty) {
      selectedActId = null;
    }
  }

  void selectCourse(String id) {
    selectedCourseId = id;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    notifyListeners();
  }

  void selectPeriod(int p) {
    period = p.clamp(1, state.settings.nper);
    state.settings.period = period;
    selectedActId = null;
    _syncSelection();
    _persist();
  }

  void selectCategory(String catId) {
    selectedCatId = catId;
    selectedActId = null;
    _syncSelection();
    notifyListeners();
  }

  void selectActivity(String actId) {
    selectedActId = actId;
    notifyListeners();
  }

  void selectDate(String iso) {
    selectedDate = iso;
    notifyListeners();
  }

  void setTheme(String themeId) {
    state.settings.themeId = themeId;
    _persist();
  }

  void setSalonCols(int delta) {
    state.settings.salonCols = (state.settings.salonCols + delta).clamp(2, 8);
    _persist();
  }

  // ---------- Cursos y estudiantes ----------
  void addCourse(String name, String subject) {
    final c = Course(id: genUid(), name: name.trim(), subject: subject.trim());
    yearData.courses.add(c);
    yearData.categories[c.id] = [
      GradeCategory(id: genUid(), name: 'Tareas', pct: 20),
      GradeCategory(id: genUid(), name: 'Talleres', pct: 20),
      GradeCategory(id: genUid(), name: 'Laboratorio', pct: 25),
      GradeCategory(id: genUid(), name: 'Quices', pct: 15),
      GradeCategory(id: genUid(), name: 'Evaluación', pct: 20),
    ];
    selectedCourseId = c.id;
    _syncSelection();
    _persist();
  }

  void addStudent({
    required String name,
    required bool pref,
    String guardianName = '',
    String guardianPhone = '',
  }) {
    final c = currentCourse;
    if (c == null) return;
    yearData.students.add(Student(
      id: genUid(),
      courseId: c.id,
      name: name.trim(),
      pref: pref,
      guardian: Guardian(
        name: guardianName.trim(),
        phone: guardianPhone.trim(),
      ),
    ));
    _persist();
  }

  void togglePreferential(String studentId) {
    final idx = yearData.students.indexWhere((s) => s.id == studentId);
    if (idx < 0) return;
    final s = yearData.students[idx];
    yearData.students[idx] = s.copyWith(pref: !s.pref);
    _persist();
  }

  // ---------- Notas ----------
  Activity? addActivity(String name, {String? catId}) {
    final c = currentCourse;
    final cidCat = catId ?? selectedCatId;
    if (c == null || cidCat == null) return null;
    final act = Activity(
      id: genUid(),
      courseId: c.id,
      catId: cidCat,
      period: period,
      name: name.trim(),
      date: GradeCalculator.todayIso(),
    );
    yearData.activities.add(act);
    selectedActId = act.id;
    _persist();
    return act;
  }

  void setGrade(String activityId, String studentId, double? note) {
    final key = '$activityId|$studentId';
    if (note == null) {
      yearData.grades.remove(key);
    } else {
      yearData.grades[key] = note;
    }
    _persist();
  }

  int applyGradeToAll(String activityId, double note, {bool onlyEmpty = true}) {
    var count = 0;
    for (final s in currentStudents) {
      final key = '$activityId|${s.id}';
      if (onlyEmpty && yearData.grades.containsKey(key)) continue;
      yearData.grades[key] = note;
      count++;
    }
    _persist();
    return count;
  }

  Activity? ensureTodayParticipationActivity() {
    final c = currentCourse;
    if (c == null) return null;
    final cats = currentCategories;
    if (cats.isEmpty) return null;
    final partCat = cats.firstWhere(
      (k) => k.name.toLowerCase().contains('particip'),
      orElse: () => cats.first,
    );
    final today = GradeCalculator.todayIso();
    for (final a in yearData.activities) {
      if (a.courseId == c.id &&
          a.catId == partCat.id &&
          a.period == period &&
          a.date == today &&
          a.name == 'Participación') {
        return a;
      }
    }
    final created = Activity(
      id: genUid(),
      courseId: c.id,
      catId: partCat.id,
      period: period,
      name: 'Participación',
      date: today,
    );
    yearData.activities.add(created);
    return created;
  }

  Activity? findTodayParticipationActivity() {
    final c = currentCourse;
    if (c == null) return null;
    final cats = currentCategories;
    if (cats.isEmpty) return null;
    final partCat = cats.firstWhere(
      (k) => k.name.toLowerCase().contains('particip'),
      orElse: () => cats.first,
    );
    final today = GradeCalculator.todayIso();
    for (final a in yearData.activities) {
      if (a.courseId == c.id &&
          a.catId == partCat.id &&
          a.period == period &&
          a.date == today &&
          a.name == 'Participación') {
        return a;
      }
    }
    return null;
  }

  // ---------- Asistencia ----------
  AttendanceEntry attendanceOf(String studentId, [String? dateIso]) {
    final c = currentCourse;
    if (c == null) return const AttendanceEntry();
    return yearData.att[c.id]?[dateIso ?? selectedDate]?[studentId] ??
        const AttendanceEntry();
  }

  void setAttendanceStatus(String studentId, String? status, {String? dateIso}) {
    final c = currentCourse;
    if (c == null) return;
    final dt = dateIso ?? selectedDate;
    final byCourse = yearData.att.putIfAbsent(c.id, () => {});
    final byDate = byCourse.putIfAbsent(dt, () => {});
    final cur = byDate[studentId] ?? const AttendanceEntry();
    final next = (cur.status == status) ? null : status;
    byDate[studentId] = cur.copyWith(status: next, clearStatus: next == null);
    _persist();
  }

  void cycleAttendance(String studentId, {bool quickPA = false}) {
    final cur = attendanceOf(studentId).status;
    String? next;
    if (quickPA) {
      next = cur == 'P' ? 'A' : 'P';
    } else {
      const seq = <String?>[null, 'P', 'A', 'R', 'E'];
      next = seq[(seq.indexOf(cur) + 1) % seq.length];
    }
    final c = currentCourse;
    if (c == null) return;
    final byCourse = yearData.att.putIfAbsent(c.id, () => {});
    final byDate = byCourse.putIfAbsent(selectedDate, () => {});
    final entry = byDate[studentId] ?? const AttendanceEntry();
    byDate[studentId] = entry.copyWith(status: next, clearStatus: next == null);
    _persist();
  }

  void markAllPresent() {
    final c = currentCourse;
    if (c == null) return;
    final byCourse = yearData.att.putIfAbsent(c.id, () => {});
    final byDate = byCourse.putIfAbsent(selectedDate, () => {});
    for (final s in currentStudents) {
      final cur = byDate[s.id];
      if (cur == null || cur.status == null) {
        byDate[s.id] = (cur ?? const AttendanceEntry()).copyWith(status: 'P');
      }
    }
    _persist();
  }

  void toggleUniform(String studentId) {
    final c = currentCourse;
    if (c == null) return;
    final byCourse = yearData.att.putIfAbsent(c.id, () => {});
    final byDate = byCourse.putIfAbsent(selectedDate, () => {});
    final cur = byDate[studentId] ?? const AttendanceEntry();
    byDate[studentId] = cur.copyWith(uniform: !cur.uniform);
    _persist();
  }

  void setExcuse(String studentId, String? reason) {
    final c = currentCourse;
    if (c == null) return;
    final byCourse = yearData.att.putIfAbsent(c.id, () => {});
    final byDate = byCourse.putIfAbsent(selectedDate, () => {});
    final cur = byDate[studentId] ?? const AttendanceEntry();
    final trimmed = (reason ?? '').trim();
    byDate[studentId] = cur.copyWith(
      excuse: trimmed.isEmpty ? null : trimmed,
      clearExcuse: trimmed.isEmpty,
    );
    _persist();
  }

  // ---------- Observador de convivencia ----------
  List<Observation> observationsForCurrentCourse({String? typeFilter}) {
    final c = currentCourse;
    if (c == null) return const [];
    final list = yearData.obs
        .where((o) =>
            o.courseId == c.id &&
            (typeFilter == null || typeFilter.isEmpty || o.type == typeFilter))
        .toList()
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.ts.compareTo(a.ts);
      });
    return list;
  }

  void addObservation({
    required String studentId,
    required String type,
    required String cat,
    String note = '',
    String commitment = '',
  }) {
    final c = currentCourse;
    if (c == null) return;
    yearData.obs.add(Observation(
      id: genUid(),
      courseId: c.id,
      studentId: studentId,
      date: GradeCalculator.todayIso(),
      ts: DateTime.now().millisecondsSinceEpoch,
      type: type,
      cat: cat,
      note: note.trim(),
      commitment: commitment.trim(),
      by: state.settings.docente,
    ));
    _persist();
  }

  void toggleObservationAck(String obsId) {
    final idx = yearData.obs.indexWhere((o) => o.id == obsId);
    if (idx < 0) return;
    yearData.obs[idx] = yearData.obs[idx].copyWith(ack: !yearData.obs[idx].ack);
    _persist();
  }

  void deleteObservation(String obsId) {
    yearData.obs.removeWhere((o) => o.id == obsId);
    _persist();
  }

  // ---------- Plano del aula y grupos ----------
  List<String?> salonLayout() {
    final c = currentCourse;
    if (c == null) return const [];
    final students = currentStudents;
    final ids = students.map((s) => s.id).toSet();
    final cols = state.settings.salonCols;
    final total = students.isEmpty ? cols : ((students.length + cols - 1) ~/ cols) * cols;
    final key = '${c.id}|salon';
    final raw = yearData.layouts[key] ?? <String?>[];
    final seen = <String>{};
    final out = List<String?>.filled(total, null);
    for (var i = 0; i < total && i < raw.length; i++) {
      final sid = raw[i];
      if (sid != null && ids.contains(sid) && !seen.contains(sid)) {
        out[i] = sid;
        seen.add(sid);
      }
    }
    for (final s in students) {
      if (!seen.contains(s.id)) {
        final emptySlot = out.indexWhere((e) => e == null);
        if (emptySlot >= 0) {
          out[emptySlot] = s.id;
          seen.add(s.id);
        }
      }
    }
    yearData.layouts[key] = out;
    return out;
  }

  void swapSeats(int i, int j) {
    final c = currentCourse;
    if (c == null || i == j) return;
    final arr = List<String?>.from(salonLayout());
    if (i < 0 || j < 0 || i >= arr.length || j >= arr.length) return;
    final tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
    yearData.layouts['${c.id}|salon'] = arr;
    _persist();
  }

  void reorderSeats(String mode) {
    final c = currentCourse;
    if (c == null) return;
    final students = List<Student>.from(currentStudents);
    if (mode == 'shuffle') {
      students.shuffle();
    } else if (mode == 'pref') {
      students.sort((a, b) {
        if (a.pref != b.pref) return a.pref ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }
    final cols = state.settings.salonCols;
    final total = students.isEmpty ? cols : ((students.length + cols - 1) ~/ cols) * cols;
    final arr = List<String?>.filled(total, null);
    for (var i = 0; i < students.length; i++) {
      arr[i] = students[i].id;
    }
    yearData.layouts['${c.id}|salon'] = arr;
    _persist();
  }

  CourseGroups? get currentGroups {
    final c = currentCourse;
    if (c == null) return null;
    final raw = yearData.groups[c.id];
    if (raw == null) return null;
    final activeIds = currentStudents.map((s) => s.id).toSet();
    final cleaned = raw.teams
        .map((t) => t.where(activeIds.contains).toList())
        .where((t) => t.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return null;
    return CourseGroups(
      ts: raw.ts,
      mode: raw.mode,
      strat: raw.strat,
      teams: cleaned,
    );
  }

  void generateTeams({
    required String mode,
    required int value,
    required String strategy,
    required bool onlyPresentToday,
  }) {
    final c = currentCourse;
    if (c == null) return;
    final pool = currentStudents.where((s) {
      if (!onlyPresentToday) return true;
      final st = attendanceOf(s.id).status;
      return st != 'A' && st != 'E';
    }).toList();
    final teams = GradeCalculator.buildTeams(
      yearData: yearData,
      courseId: c.id,
      period: period,
      pool: pool,
      mode: mode,
      value: value,
      strategy: strategy,
      currentLayout: salonLayout(),
    );
    if (teams.isEmpty) return;
    yearData.groups[c.id] = CourseGroups(
      ts: DateTime.now().millisecondsSinceEpoch,
      mode: mode,
      strat: strategy,
      teams: teams,
    );
    _persist();
  }

  void swapStudentsAcrossTeams(String sidA, String sidB) {
    final c = currentCourse;
    final g = currentGroups;
    if (c == null || g == null || sidA == sidB) return;
    final teams = g.teams.map((t) => List<String>.from(t)).toList();
    int? tiA, siA, tiB, siB;
    for (var ti = 0; ti < teams.length; ti++) {
      final a = teams[ti].indexOf(sidA);
      if (a >= 0) {
        tiA = ti;
        siA = a;
      }
      final b = teams[ti].indexOf(sidB);
      if (b >= 0) {
        tiB = ti;
        siB = b;
      }
    }
    if (tiA == null || siA == null || tiB == null || siB == null) return;
    teams[tiA][siA] = sidB;
    teams[tiB][siB] = sidA;
    yearData.groups[c.id] = CourseGroups(
      ts: DateTime.now().millisecondsSinceEpoch,
      mode: g.mode,
      strat: g.strat,
      teams: teams,
    );
    _persist();
  }

  void applyTeamsToLayout() {
    final c = currentCourse;
    final g = currentGroups;
    if (c == null || g == null) return;
    final grouped = g.teams.expand((t) => t).toList();
    final groupedSet = grouped.toSet();
    final rest = currentStudents
        .map((s) => s.id)
        .where((id) => !groupedSet.contains(id))
        .toList();
    final order = [...grouped, ...rest];
    final cols = state.settings.salonCols;
    final total = order.isEmpty ? cols : ((order.length + cols - 1) ~/ cols) * cols;
    final arr = List<String?>.filled(total, null);
    for (var i = 0; i < order.length; i++) {
      arr[i] = order[i];
    }
    yearData.layouts['${c.id}|salon'] = arr;
    _persist();
  }

  int applyTeamGrades(
    Map<int, double> teamNotes, {
    required bool skipAbsentToday,
  }) {
    final g = currentGroups;
    if (g == null || teamNotes.isEmpty) return 0;
    final act = ensureTodayParticipationActivity();
    if (act == null) return 0;
    var count = 0;
    teamNotes.forEach((ti, note) {
      if (ti >= 0 && ti < g.teams.length) {
        for (final sid in g.teams[ti]) {
          if (skipAbsentToday) {
            final st = attendanceOf(sid).status;
            if (st == 'A' || st == 'E') continue;
          }
          yearData.grades['${act.id}|$sid'] = note;
          count++;
        }
      }
    });
    _persist();
    return count;
  }

  // ---------- Importación / Exportación compatible ----------
  String importBackupJson(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('El texto no es un respaldo JSON válido.');
    }
    final next = AppState.fromBackupJson(Map<String, dynamic>.from(decoded));
    state = next;
    period = state.settings.period.clamp(1, state.settings.nper);
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    _persist();
    return '${yearData.courses.length} curso(s) y ${yearData.students.length} estudiante(s) importados (${state.year}).';
  }

  String exportBackupJson() => jsonEncode(state.toJson());

  void loadDemo() {
    state = buildDemoState();
    period = state.settings.period;
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    _persist();
  }
}
