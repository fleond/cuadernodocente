import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../services/drive_sync_service.dart';
import '../services/grade_calculator.dart';
import '../services/media_storage_service.dart';
import '../services/reminder_service.dart';

class AppController extends ChangeNotifier {
  static const _profilesKey = 'cuaderno_flutter_profiles_v1';
  static const _baseStateKey = 'cuaderno_flutter_state_v1';
  static const _baseSnapsKey = 'cuaderno_flutter_snaps_v1';
  static const _baseAuthKey = 'cuaderno_flutter_auth_v1';
  static const _baseMetaKey = 'cuaderno_flutter_sync_v1';

  List<UserProfile> profiles = [
    const UserProfile(id: 'main', name: 'Usuario principal'),
  ];
  String activeProfileId = 'main';
  bool askProfileOnStart = true;
  bool needsProfileGate = false;

  AppState state = buildDemoState();
  List<LocalSnapshot> snapshots = [];
  SyncAuth syncAuth = SyncAuth();
  SyncMeta syncMeta = SyncMeta();
  bool syncBusy = false;
  String syncError = '';
  Timer? _autoSyncTimer;

  String? selectedCourseId;
  String? selectedLabId;
  int period = 4;
  String selectedDate = GradeCalculator.todayIso();
  String? selectedCatId;
  String? selectedActId;
  bool loaded = false;

  AppController() {
    _syncSelection();
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    super.dispose();
  }

  String get _suf => activeProfileId == 'main' ? '' : '__$activeProfileId';
  String get _stateKey => '$_baseStateKey$_suf';
  String get _snapsKey => '$_baseSnapsKey$_suf';
  String get _authKey => '$_baseAuthKey$_suf';
  String get _metaKey => '$_baseMetaKey$_suf';

  UserProfile get activeProfile => profiles.firstWhere(
        (p) => p.id == activeProfileId,
        orElse: () => profiles.first,
      );

  static String hashPin(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt|$pin')).toString().substring(0, 24);

  static bool verifyPin(UserProfile p, String pin) =>
      !p.hasPin || hashPin(pin.trim(), p.salt) == p.pinHash;

  YearData get yearData => state.currentYear;

  Course? get currentCourse {
    if (yearData.courses.isEmpty) return null;
    return yearData.courses.firstWhere(
      (c) => c.id == selectedCourseId,
      orElse: () => yearData.courses.first,
    );
  }

  LabConfig? get currentLab {
    if (state.labs.isEmpty) return null;
    return state.labs.firstWhere(
      (l) => l.id == selectedLabId,
      orElse: () => state.labs.first,
    );
  }

  String displayName(Student s) =>
      GradeCalculator.displayName(s, state.settings);

  List<Student> studentsForCurrentCourse({bool includeInactive = false}) {
    final c = currentCourse;
    if (c == null) return const [];
    return GradeCalculator.studentsFor(
      yearData,
      c.id,
      settings: state.settings,
      includeInactive: includeInactive,
    );
  }

  List<Student> get currentStudents =>
      studentsForCurrentCourse(includeInactive: false);

  List<GradeCategory> get currentCategories {
    final c = currentCourse;
    if (c == null) return const [];
    return yearData.categories[c.id] ?? const [];
  }

  Future<void> init() async {
    await MediaStorageService.warmUp();
    try {
      final prefs = await SharedPreferences.getInstance();
      final pRaw = prefs.getString(_profilesKey);
      if (pRaw != null && pRaw.isNotEmpty) {
        final pj = jsonDecode(pRaw);
        if (pj is Map) {
          final list = (pj['list'] is List)
              ? (pj['list'] as List)
                  .whereType<Map>()
                  .map((e) => UserProfile.fromJson(Map<String, dynamic>.from(e)))
                  .toList()
              : <UserProfile>[];
          if (list.isNotEmpty) profiles = list;
          activeProfileId = (pj['active'] ?? profiles.first.id).toString();
          if (!profiles.any((p) => p.id == activeProfileId)) {
            activeProfileId = profiles.first.id;
          }
          askProfileOnStart = pj['ask'] != false;
        }
      }
      await _loadActiveProfileData(prefs);
      needsProfileGate =
          (profiles.length > 1 && askProfileOnStart) || activeProfile.hasPin;
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Future<void> _loadActiveProfileData(SharedPreferences prefs) async {
    final raw = prefs.getString(_stateKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        state = AppState.fromBackupJson(Map<String, dynamic>.from(decoded));
      }
    } else if (activeProfileId != 'main') {
      state = AppState.empty();
      state.settings.docente = activeProfile.name;
    }

    final sRaw = prefs.getString(_snapsKey);
    if (sRaw != null && sRaw.isNotEmpty) {
      final sj = jsonDecode(sRaw);
      if (sj is List) {
        snapshots = sj
            .whereType<Map>()
            .map((e) => LocalSnapshot.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } else {
      snapshots = [];
    }

    final aRaw = prefs.getString(_authKey);
    syncAuth = (aRaw != null && aRaw.isNotEmpty)
        ? SyncAuth.fromJson(Map<String, dynamic>.from(jsonDecode(aRaw) as Map))
        : SyncAuth();

    final mRaw = prefs.getString(_metaKey);
    syncMeta = (mRaw != null && mRaw.isNotEmpty)
        ? SyncMeta.fromJson(Map<String, dynamic>.from(jsonDecode(mRaw) as Map))
        : SyncMeta();

    period = state.settings.period.clamp(1, state.settings.nper);
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    if (syncAuth.isConnected && state.settings.autoSyncDrive) {
      _scheduleAutoSync(const Duration(seconds: 3));
    }
    if (state.settings.classReminders || state.settings.weeklyBackupReminder) {
      ReminderService.syncAll(state);
    }
  }

  void _scheduleAutoSync(Duration delay) {
    _autoSyncTimer?.cancel();
    if (!syncAuth.isConnected || !state.settings.autoSyncDrive) return;
    _autoSyncTimer = Timer(delay, () {
      if (!syncAuth.isConnected || !state.settings.autoSyncDrive || syncBusy) {
        return;
      }
      syncNow(silent: true);
    });
  }

  void onAppResumed() {
    if (!syncAuth.isConnected || !state.settings.autoSyncDrive || syncBusy) {
      return;
    }
    final elapsed =
        DateTime.now().millisecondsSinceEpoch - syncMeta.lastSync;
    if (elapsed > 60000 || syncMeta.dirty) {
      syncNow(silent: true);
    }
  }

  Future<void> _saveProfiles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _profilesKey,
        jsonEncode({
          'active': activeProfileId,
          'ask': askProfileOnStart,
          'list': profiles.map((p) => p.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Future<void> _persist({bool markDirty = true}) async {
    if (markDirty && syncAuth.isConnected) {
      syncMeta.dirty = true;
      if (loaded && state.settings.autoSyncDrive) {
        _scheduleAutoSync(const Duration(seconds: 25));
      }
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stateKey, jsonEncode(state.toJson()));
      await prefs.setString(_metaKey, jsonEncode(syncMeta.toJson()));
    } catch (_) {}
  }

  Future<void> _persistSync() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_authKey, jsonEncode(syncAuth.toJson()));
      await prefs.setString(_metaKey, jsonEncode(syncMeta.toJson()));
    } catch (_) {}
  }

  Future<void> _persistSnaps() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _snapsKey,
        jsonEncode(snapshots.map((s) => s.toJson()).toList()),
      );
    } catch (_) {}
  }

  void _syncSelection() {
    if (state.labs.isNotEmpty &&
        (selectedLabId == null ||
            !state.labs.any((l) => l.id == selectedLabId))) {
      selectedLabId = state.labs.first.id;
    }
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

  void setAccent(String accentKey) {
    state.settings.accentKey = accentKey;
    _persist();
  }

  void setTextScale(double scale) {
    state.settings.textScale = scale.clamp(0.85, 1.25);
    _persist();
  }

  void updateSettings({
    String? docente,
    String? asignatura,
    String? institucion,
    double? pass,
    double? absMin,
    int? umbral,
    String? pais,
    int? nper,
    int? nap,
    String? fmtn,
    int? keepSnaps,
  }) {
    final s = state.settings;
    if (docente != null) s.docente = docente.trim();
    if (asignatura != null) s.asignatura = asignatura.trim();
    if (institucion != null) s.institucion = institucion.trim();
    if (pass != null) {
      s.pass = pass.clamp(s.scale.minGrade, s.scale.maxGrade);
    }
    if (absMin != null) {
      s.absMin = absMin.clamp(s.scale.minGrade, s.scale.maxGrade);
    }
    if (umbral != null) s.umbral = umbral.clamp(1, 50);
    if (pais != null) s.pais = pais.trim();
    if (nper != null) {
      s.nper = nper.clamp(1, 6);
      if (period > s.nper) period = s.nper;
      if (s.period > s.nper) s.period = s.nper;
    }
    if (nap != null) s.nap = nap == 1 ? 1 : 2;
    if (fmtn != null) s.fmtn = fmtn == 'an' ? 'an' : 'na';
    if (keepSnaps != null) s.keepSnaps = keepSnaps.clamp(1, 30);
    _persist();
  }

  // ---------- Escala de valoración (SIEE / desempeños) ----------
  double? parseGrade(String raw) => GradeCalculator.parseNote(
        raw,
        min: state.settings.scale.minGrade,
        max: state.settings.scale.maxGrade,
      );

  void setScaleEnabled(bool enabled) {
    state.settings.scale = state.settings.scale.copyWith(enabled: enabled);
    _persist();
  }

  void setScalePreset(String presetId) {
    final next = PerformanceScale.preset(presetId);
    state.settings.scale = next;
    if (presetId == 'latam_10') {
      state.settings.pass = 6.0;
      state.settings.absMin = 1.0;
    } else if (presetId == 'pct_100') {
      state.settings.pass = 60.0;
      state.settings.absMin = 10.0;
    } else {
      state.settings.pass = 3.0;
      state.settings.absMin = 1.0;
    }
    _persist();
  }

  void updateScale(PerformanceScale scale) {
    state.settings.scale = scale;
    _persist();
  }

  // ---------- Recordatorios locales ----------
  Future<int> updateReminders({
    bool? classReminders,
    int? reminderMinutes,
    bool? weeklyBackupReminder,
  }) async {
    final s = state.settings;
    final turningOn = (classReminders == true && !s.classReminders) ||
        (weeklyBackupReminder == true && !s.weeklyBackupReminder);
    if (turningOn) {
      await ReminderService.requestPermission();
    }
    if (classReminders != null) s.classReminders = classReminders;
    if (reminderMinutes != null) {
      s.reminderMinutes = reminderMinutes.clamp(5, 60);
    }
    if (weeklyBackupReminder != null) {
      s.weeklyBackupReminder = weeklyBackupReminder;
    }
    _persist();
    return ReminderService.syncAll(state);
  }

  Future<void> sendTestReminder() => ReminderService.sendTestNotification();

  // ---------- Rúbricas y listas de cotejo ----------
  Rubric? rubricById(String id) {
    if (id.isEmpty) return null;
    for (final r in state.rubrics) {
      if (r.id == id) return r;
    }
    return null;
  }

  void addRubric(Rubric rubric) {
    state.rubrics.insert(0, rubric);
    _persist();
  }

  void updateRubric(Rubric rubric) {
    final idx = state.rubrics.indexWhere((r) => r.id == rubric.id);
    if (idx < 0) {
      state.rubrics.insert(0, rubric);
    } else {
      state.rubrics[idx] = rubric;
    }
    _persist();
  }

  void deleteRubric(String id) {
    state.rubrics.removeWhere((r) => r.id == id);
    for (var i = 0; i < yearData.activities.length; i++) {
      if (yearData.activities[i].rubricId == id) {
        yearData.activities[i] = yearData.activities[i].copyWith(rubricId: '');
      }
    }
    _persist();
  }

  void linkActivityRubric(String actId, String rubricId) {
    final idx = yearData.activities.indexWhere((a) => a.id == actId);
    if (idx < 0) return;
    yearData.activities[idx] =
        yearData.activities[idx].copyWith(rubricId: rubricId);
    _persist();
  }

  RubricEval? rubricEvalFor(String actId, String studentId) =>
      yearData.rubricEvals['$actId|$studentId'];

  void saveRubricEval(String actId, String studentId, RubricEval eval) {
    yearData.rubricEvals['$actId|$studentId'] = eval;
    setGrade(actId, studentId, eval.score);
  }

  void deleteRubricEval(String actId, String studentId) {
    yearData.rubricEvals.remove('$actId|$studentId');
    _persist();
  }

  void setAutoSyncDrive(bool enabled) {
    state.settings.autoSyncDrive = enabled;
    if (!enabled) {
      _autoSyncTimer?.cancel();
    } else if (syncAuth.isConnected && syncMeta.dirty) {
      _scheduleAutoSync(const Duration(seconds: 3));
    }
    _persist();
  }

  // ---------- Años lectivos ----------
  List<String> get yearList {
    final keys = state.years.keys.toList()..sort();
    return keys.reversed.toList();
  }

  void selectYear(String y) {
    if (!state.years.containsKey(y)) return;
    state.year = y;
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    _persist();
  }

  String? createYear(
    String name, {
    String? copyFromYear,
    bool copyCourses = true,
    bool copyCats = true,
    bool copySched = true,
    bool copyStudents = false,
  }) {
    final clean = name.trim();
    if (clean.isEmpty || state.years.containsKey(clean)) return null;
    final fresh = YearData();
    if (copyFromYear != null && state.years.containsKey(copyFromYear)) {
      final src = state.years[copyFromYear]!;
      if (copyCourses) {
        fresh.courses = src.courses.map((c) => Course.fromJson(c.toJson())).toList();
        if (copyCats) {
          src.categories.forEach((cid, list) {
            fresh.categories[cid] =
                list.map((k) => GradeCategory.fromJson(k.toJson())).toList();
          });
        }
        if (copySched) {
          fresh.sched = src.sched
              .map((b) => ScheduleBlock.fromJson(b.toJson()))
              .toList();
        }
        if (copyStudents) {
          fresh.students = src.students
              .where((s) => !s.off)
              .map((s) => Student.fromJson(s.toJson()))
              .toList();
        }
      }
    }
    state.years[clean] = fresh;
    state.year = clean;
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    _persist();
    return clean;
  }

  bool deleteYear(String y) {
    if (!state.years.containsKey(y) || state.years.length <= 1) return false;
    takeSnapshot('Antes de eliminar año $y');
    state.years.remove(y);
    if (state.year == y) {
      final sorted = state.years.keys.toList()..sort();
      state.year = sorted.last;
    }
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    _persist();
    return true;
  }

  // ---------- Multiusuario con PIN ----------
  Future<bool> enterProfile(String profileId, {String pin = ''}) async {
    final target = profiles.where((p) => p.id == profileId);
    if (target.isEmpty) return false;
    final p = target.first;
    if (!verifyPin(p, pin)) return false;
    activeProfileId = p.id;
    needsProfileGate = false;
    await _saveProfiles();
    try {
      final prefs = await SharedPreferences.getInstance();
      await _loadActiveProfileData(prefs);
    } catch (_) {}
    notifyListeners();
    return true;
  }

  void lockGate() {
    needsProfileGate = true;
    notifyListeners();
  }

  Future<void> saveProfile({
    String? id,
    required String name,
    String pin = '',
    bool removePin = false,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    if (id == null) {
      final salt = pin.isNotEmpty ? genUid() : '';
      final p = UserProfile(
        id: 'u${genUid()}',
        name: cleanName,
        pinHash: pin.isNotEmpty ? hashPin(pin, salt) : '',
        salt: salt,
        created: DateTime.now().millisecondsSinceEpoch,
      );
      profiles.add(p);
    } else {
      final idx = profiles.indexWhere((p) => p.id == id);
      if (idx < 0) return;
      final cur = profiles[idx];
      var nextHash = cur.pinHash;
      var nextSalt = cur.salt;
      if (removePin) {
        nextHash = '';
        nextSalt = '';
      } else if (pin.isNotEmpty) {
        nextSalt = genUid();
        nextHash = hashPin(pin, nextSalt);
      }
      profiles[idx] = cur.copyWith(
        name: cleanName,
        pinHash: nextHash,
        salt: nextSalt,
      );
    }
    await _saveProfiles();
    notifyListeners();
  }

  Future<void> deleteProfile(String id) async {
    if (id == activeProfileId || profiles.length <= 1) return;
    profiles.removeWhere((p) => p.id == id);
    await _saveProfiles();
    try {
      final prefs = await SharedPreferences.getInstance();
      final suf = id == 'main' ? '' : '__$id';
      for (final base in [
        _baseStateKey,
        _baseSnapsKey,
        _baseAuthKey,
        _baseMetaKey,
      ]) {
        await prefs.remove('$base$suf');
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setAskProfileOnStart(bool ask) async {
    askProfileOnStart = ask;
    await _saveProfiles();
    notifyListeners();
  }

  // ---------- Copias de seguridad (Snapshots + Archivo JSON) ----------
  void takeSnapshot(String label) {
    final snap = LocalSnapshot(
      id: genUid(),
      ts: DateTime.now().millisecondsSinceEpoch,
      label: label,
      json: exportBackupJson(),
    );
    snapshots.insert(0, snap);
    final keep = state.settings.keepSnaps.clamp(1, 30);
    if (snapshots.length > keep) snapshots = snapshots.sublist(0, keep);
    _persistSnaps();
  }

  void restoreSnapshot(String snapId) {
    final matches = snapshots.where((s) => s.id == snapId);
    if (matches.isEmpty) return;
    takeSnapshot('Antes de restaurar');
    importBackupJson(matches.first.json);
  }

  void deleteSnapshot(String snapId) {
    snapshots.removeWhere((s) => s.id == snapId);
    _persistSnaps();
  }

  Future<String> shareOrSaveBackupFile() async {
    final json = exportBackupJson();
    final name = 'copia-docente-${GradeCalculator.todayIso()}.json';
    if (Platform.isAndroid || Platform.isIOS) {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/$name');
      await f.writeAsString(json, flush: true);
      await Share.shareXFiles([XFile(f.path)],
          subject: 'Copia de seguridad Cuaderno del docente');
      return f.path;
    }
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        final loc = await fs.getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: const [
            fs.XTypeGroup(label: 'Copia JSON', extensions: ['json']),
          ],
        );
        if (loc != null && loc.path.isNotEmpty) {
          final target = loc.path.toLowerCase().endsWith('.json')
              ? loc.path
              : '${loc.path}.json';
          final f = File(target);
          await f.writeAsString(json, flush: true);
          return f.path;
        }
      } catch (_) {}
    }
    final docs = await getApplicationDocumentsDirectory();
    final outDir =
        Directory('${docs.path}${Platform.pathSeparator}CuadernoDocente');
    if (!await outDir.exists()) await outDir.create(recursive: true);
    final f = File('${outDir.path}${Platform.pathSeparator}$name');
    await f.writeAsString(json, flush: true);
    return f.path;
  }

  Future<String?> pickAndImportBackupFile() async {
    final file = await fs.openFile(
      acceptedTypeGroups: Platform.isAndroid
          ? const []
          : const [
              fs.XTypeGroup(
                label: 'Copias de seguridad JSON',
                extensions: ['json'],
                mimeTypes: ['application/json', 'text/plain'],
              ),
            ],
    );
    if (file == null) return null;
    final content = await file.readAsString();
    takeSnapshot('Antes de importar archivo');
    return importBackupJson(content);
  }

  Future<String?> pickStudentsTextFile() async {
    final file = await fs.openFile(
      acceptedTypeGroups: Platform.isAndroid
          ? const []
          : const [
              fs.XTypeGroup(
                label: 'Listas CSV o texto',
                extensions: ['csv', 'txt', 'tsv'],
                mimeTypes: ['text/csv', 'text/plain'],
              ),
            ],
    );
    if (file == null) return null;
    return file.readAsString();
  }

  void wipeAllData() {
    takeSnapshot('Antes de borrar todo');
    state = AppState.empty();
    period = state.settings.period;
    selectedCourseId = null;
    selectedCatId = null;
    selectedActId = null;
    _syncSelection();
    _persist();
  }

  // ---------- Sincronización con Google Drive ----------
  String get syncFileName =>
      DriveSyncService.syncFileName(activeProfileId, syncAuth.tag);

  void updateSyncCredentials({
    required String clientId,
    required String clientSecret,
    String? tag,
  }) {
    syncAuth.clientId = clientId.trim();
    syncAuth.clientSecret = clientSecret.trim();
    if (tag != null) syncAuth.tag = DriveSyncService.cleanSyncTag(tag);
    _persistSync();
  }

  String exportSyncConfigCode() => DriveSyncService.encodeConfig(syncAuth);

  void applySyncConfigCode(String code) {
    final cfg = DriveSyncService.decodeConfig(code);
    syncAuth.clientId = cfg.clientId;
    syncAuth.clientSecret = cfg.clientSecret;
    syncAuth.mode = cfg.mode;
    if (activeProfileId != 'main' && cfg.tag.isNotEmpty) {
      syncAuth.tag = cfg.tag;
    }
    _persistSync();
  }

  Future<bool> connectGoogleDrivePkce() async {
    syncBusy = true;
    syncError = '';
    notifyListeners();
    try {
      await DriveSyncService.connectPkceLoopback(syncAuth);
      await _persistSync();
      syncBusy = false;
      notifyListeners();
      await syncNow(force: true);
      return syncAuth.isConnected && syncError.isEmpty;
    } catch (e) {
      syncError = e.toString().replaceFirst('Exception: ', '');
      syncBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> cancelGoogleDriveConnect() async {
    await DriveSyncService.cancelPkceLoopback();
    syncBusy = false;
    syncError = 'Autorización cancelada.';
    notifyListeners();
  }

  Future<SyncRunResult?> syncNow({
    bool force = false,
    bool silent = false,
  }) async {
    if (!syncAuth.isConnected || syncBusy) return null;
    _autoSyncTimer?.cancel();
    syncBusy = true;
    if (!silent) syncError = '';
    notifyListeners();
    try {
      if (!syncMeta.initialized) {
        takeSnapshot('Antes de primera sincronización');
      }
      final res = await DriveSyncService.runSync(
        state: state,
        auth: syncAuth,
        meta: syncMeta,
        fileName: syncFileName,
        force: force,
      );
      period = state.settings.period.clamp(1, state.settings.nper);
      _syncSelection();
      syncBusy = false;
      syncError = '';
      await _persist(markDirty: false);
      await _persistSync();
      return res;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!silent) syncError = msg;
      syncMeta.log.insert(0, {
        'at': DateTime.now().millisecondsSinceEpoch,
        'kind': 'err',
        'msg': silent ? 'Auto-sync: $msg' : msg,
      });
      syncBusy = false;
      await _persistSync();
      return null;
    }
  }

  Future<void> disconnectGoogleDrive() async {
    _autoSyncTimer?.cancel();
    syncAuth = SyncAuth(
      clientId: syncAuth.clientId,
      clientSecret: syncAuth.clientSecret,
      mode: syncAuth.mode,
      tag: syncAuth.tag,
    );
    syncMeta = SyncMeta();
    syncError = '';
    await _persistSync();
  }

  void clearSyncConflicts() {
    syncMeta.conflicts.clear();
    _persistSync();
  }

  void setOrderMode(String mode) {
    state.settings.orden = mode == 'apellido' ? 'apellido' : 'nombre';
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

  void updateCourse(String id, String name, String subject) {
    final idx = yearData.courses.indexWhere((c) => c.id == id);
    if (idx < 0) return;
    yearData.courses[idx] =
        yearData.courses[idx].copyWith(name: name.trim(), subject: subject.trim());
    _persist();
  }

  void deleteCourse(String id) {
    final sids = yearData.students
        .where((s) => s.courseId == id)
        .map((s) => s.id)
        .toSet();
    final aids = yearData.activities
        .where((a) => a.courseId == id)
        .map((a) => a.id)
        .toSet();
    yearData.courses.removeWhere((c) => c.id == id);
    yearData.students.removeWhere((s) => s.courseId == id);
    yearData.activities.removeWhere((a) => a.courseId == id);
    yearData.grades.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.missing.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.absent.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.exempt.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.recoveries.removeWhere((r) => sids.contains(r.studentId));
    yearData.categories.remove(id);
    yearData.att.remove(id);
    yearData.groups.remove(id);
    yearData.obs.removeWhere((o) => o.courseId == id);
    yearData.layouts.removeWhere((k, _) => k.startsWith('$id|'));
    _syncSelection();
    _persist();
  }

  void addStudent({
    required String name,
    String ap = '',
    String doc = '',
    String ing = '',
    bool pref = false,
    bool off = false,
    String guardianName = '',
    String guardianRel = '',
    String guardianPhone = '',
    String guardianEmail = '',
    String? courseId,
  }) {
    final cid = courseId ?? currentCourse?.id;
    if (cid == null) return;
    yearData.students.add(Student(
      id: genUid(),
      courseId: cid,
      name: name.trim(),
      ap: ap.trim(),
      doc: doc.trim(),
      ing: ing.trim(),
      pref: pref,
      off: off,
      guardian: Guardian(
        name: guardianName.trim(),
        rel: guardianRel.trim(),
        phone: guardianPhone.trim(),
        email: guardianEmail.trim(),
      ),
    ));
    _persist();
  }

  void updateStudent(Student updated) {
    final idx = yearData.students.indexWhere((s) => s.id == updated.id);
    if (idx < 0) return;
    yearData.students[idx] = updated;
    _persist();
  }

  void deleteStudent(String id) {
    bulkDeleteStudents({id});
  }

  void togglePreferential(String studentId) {
    final idx = yearData.students.indexWhere((s) => s.id == studentId);
    if (idx < 0) return;
    final s = yearData.students[idx];
    yearData.students[idx] = s.copyWith(pref: !s.pref);
    _persist();
  }

  void bulkMoveStudents(Set<String> ids, String toCourseId) {
    for (var i = 0; i < yearData.students.length; i++) {
      if (ids.contains(yearData.students[i].id)) {
        yearData.students[i] = yearData.students[i].copyWith(courseId: toCourseId);
      }
    }
    _persist();
  }

  void bulkSetOff(Set<String> ids, bool off) {
    for (var i = 0; i < yearData.students.length; i++) {
      if (ids.contains(yearData.students[i].id)) {
        yearData.students[i] = yearData.students[i].copyWith(off: off);
      }
    }
    _persist();
  }

  void bulkDeleteStudents(Set<String> ids) {
    yearData.students.removeWhere((s) => ids.contains(s.id));
    yearData.grades.removeWhere((k, _) => ids.contains(k.split('|').last));
    yearData.missing.removeWhere((k, _) => ids.contains(k.split('|').last));
    yearData.absent.removeWhere((k, _) => ids.contains(k.split('|').last));
    yearData.exempt.removeWhere((k, _) => ids.contains(k.split('|').last));
    yearData.recoveries.removeWhere((r) => ids.contains(r.studentId));
    yearData.obs.removeWhere((o) => ids.contains(o.studentId));
    yearData.groups.updateAll((_, g) => CourseGroups(
          ts: g.ts,
          mode: g.mode,
          strat: g.strat,
          teams: g.teams
              .map((t) => t.where((id) => !ids.contains(id)).toList())
              .where((t) => t.isNotEmpty)
              .toList(),
        ));
    yearData.groups.removeWhere((_, g) => g.teams.isEmpty);
    _persist();
  }

  int importStudentsFromText(String rawText) {
    final c = currentCourse;
    if (c == null) return 0;
    var count = 0;
    for (final line in rawText.split(RegExp(r'\r?\n'))) {
      final parts = line.split(RegExp(r'[;\t]')).map((e) => e.trim()).toList();
      if (parts.isEmpty || parts.first.isEmpty) continue;
      yearData.students.add(Student(
        id: genUid(),
        courseId: c.id,
        name: parts[0],
        guardian: Guardian(
          name: parts.length > 1 ? parts[1] : '',
          phone: parts.length > 2 ? parts[2] : '',
          email: parts.length > 3 ? parts[3] : '',
        ),
      ));
      count++;
    }
    if (count > 0) _persist();
    return count;
  }

  // ---------- Categorías ----------
  void addCategory() {
    final c = currentCourse;
    if (c == null) return;
    final list = yearData.categories.putIfAbsent(c.id, () => []);
    list.add(GradeCategory(id: genUid(), name: 'Nueva categoría', pct: 0));
    _syncSelection();
    _persist();
  }

  void updateCategoryName(String catId, String name) {
    final c = currentCourse;
    if (c == null) return;
    final list = yearData.categories[c.id];
    if (list == null) return;
    final idx = list.indexWhere((k) => k.id == catId);
    if (idx < 0) return;
    list[idx] = list[idx].copyWith(
      name: name.trim().isEmpty ? 'Categoría' : name.trim(),
    );
    _persist();
  }

  void changeCategoryPct(String catId, int delta) {
    final c = currentCourse;
    if (c == null) return;
    final list = yearData.categories[c.id];
    if (list == null) return;
    final idx = list.indexWhere((k) => k.id == catId);
    if (idx < 0) return;
    list[idx] = list[idx].copyWith(pct: (list[idx].pct + delta).clamp(0, 100));
    _persist();
  }

  void deleteCategory(String catId) {
    final c = currentCourse;
    if (c == null) return;
    yearData.categories[c.id]?.removeWhere((k) => k.id == catId);
    final aids = yearData.activities
        .where((a) => a.catId == catId)
        .map((a) => a.id)
        .toSet();
    yearData.activities.removeWhere((a) => a.catId == catId);
    yearData.grades.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.missing.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.absent.removeWhere((k, _) => aids.contains(k.split('|').first));
    yearData.exempt.removeWhere((k, _) => aids.contains(k.split('|').first));
    _syncSelection();
    _persist();
  }

  int copyCategoriesToOtherCourses() {
    final src = currentCourse;
    if (src == null) return 0;
    final srcCats = yearData.categories[src.id] ?? const <GradeCategory>[];
    var copied = 0;
    for (final c in yearData.courses) {
      if (c.id == src.id) continue;
      final existing = yearData.categories[c.id] ?? const <GradeCategory>[];
      yearData.categories[c.id] = srcCats.map((k) {
        final matches = existing.where((o) => o.name == k.name);
        final match = matches.isEmpty ? null : matches.first;
        return GradeCategory(
          id: match?.id ?? genUid(),
          name: k.name,
          pct: k.pct,
        );
      }).toList();
      copied++;
    }
    _persist();
    return copied;
  }

  // ---------- Notas, no entregó, no presentes, exenciones y recuperaciones ----------
  Activity? addActivity(
    String name, {
    String? catId,
    String? date,
    String kind = 'num',
    int targetCount = 4,
    List<String> criteriaIds = const [],
  }) {
    final c = currentCourse;
    final cidCat = catId ?? selectedCatId;
    if (c == null || cidCat == null) return null;
    final act = Activity(
      id: genUid(),
      courseId: c.id,
      catId: cidCat,
      period: period,
      name: name.trim(),
      date: (date != null && date.isNotEmpty) ? date : GradeCalculator.todayIso(),
      kind: kind == 'count' ? 'count' : 'num',
      targetCount: targetCount.clamp(1, 50),
      criteriaIds: List<String>.from(criteriaIds),
    );
    yearData.activities.add(act);
    selectedActId = act.id;
    _persist();
    return act;
  }

  void updateActivity(
    String id,
    String name,
    String date, {
    String? catId,
    String? kind,
    int? targetCount,
    List<String>? criteriaIds,
  }) {
    final idx = yearData.activities.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    yearData.activities[idx] = yearData.activities[idx].copyWith(
      name: name.trim(),
      date: date,
      catId: catId,
      kind: kind,
      targetCount: targetCount?.clamp(1, 50),
      criteriaIds: criteriaIds,
    );
    _persist();
  }

  void deleteActivity(String id) {
    yearData.activities.removeWhere((a) => a.id == id);
    yearData.grades.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.missing.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.absent.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.exempt.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.rubricEvals.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.gradeMods.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.gradeNotes.removeWhere((k, _) => k.startsWith('$id|'));
    yearData.activityCounts.removeWhere((k, _) => k.startsWith('$id|'));
    selectedActId = null;
    _syncSelection();
    _persist();
  }

  // ---------- Conteo rápido de actividades (ej. ✓ 2/4) ----------
  int? countFor(String activityId, String studentId) =>
      yearData.activityCounts['$activityId|$studentId'];

  double? setActivityCount(
    Activity act,
    String studentId,
    int? count, {
    String? obs,
  }) {
    final key = '${act.id}|$studentId';
    if (obs != null) {
      final clean = obs.trim();
      if (clean.isEmpty) {
        yearData.gradeNotes.remove(key);
      } else {
        yearData.gradeNotes[key] = clean;
      }
    }
    if (count == null) {
      yearData.activityCounts.remove(key);
      yearData.gradeMods.remove(key);
      setGrade(act.id, studentId, null);
      return null;
    }
    final clamped = count.clamp(0, act.targetCount);
    yearData.activityCounts[key] = clamped;
    final score = GradeCalculator.countToGrade(
      clamped,
      act.targetCount,
      state.settings.scale,
    );
    setGrade(act.id, studentId, score);
    return score;
  }

  /// Suma +1 al conteo del estudiante con un solo toque en la planilla.
  /// Devuelve `(count, reachedMaxBefore)` para que la UI informe si ya estaba en la meta.
  ({int count, double score, bool alreadyMax}) incrementActivityCount(
    Activity act,
    String studentId,
  ) {
    final cur = countFor(act.id, studentId) ?? 0;
    if (cur >= act.targetCount) {
      final score = GradeCalculator.countToGrade(
        act.targetCount,
        act.targetCount,
        state.settings.scale,
      );
      return (count: act.targetCount, score: score, alreadyMax: true);
    }
    final next = cur + 1;
    final score = setActivityCount(act, studentId, next)!;
    return (count: next, score: score, alreadyMax: false);
  }

  // ---------- Criterios / Competencias / DBA ----------
  EvalCriterion? criterionById(String id) {
    for (final c in state.criteria) {
      if (c.id == id) return c;
    }
    return null;
  }

  void saveCriterion(EvalCriterion c) {
    final idx = state.criteria.indexWhere((e) => e.id == c.id);
    if (idx < 0) {
      state.criteria.add(c);
    } else {
      state.criteria[idx] = c;
    }
    _persist();
  }

  void deleteCriterion(String id) {
    state.criteria.removeWhere((e) => e.id == id);
    for (var i = 0; i < yearData.activities.length; i++) {
      final a = yearData.activities[i];
      if (a.criteriaIds.contains(id)) {
        yearData.activities[i] = a.copyWith(
          criteriaIds: a.criteriaIds.where((x) => x != id).toList(),
        );
      }
    }
    _persist();
  }

  void loadSampleCriteria() {
    final existingCodes = state.criteria.map((c) => c.code.toLowerCase()).toSet();
    for (final sample in EvalCriterion.sampleCriteria()) {
      if (!existingCodes.contains(sample.code.toLowerCase())) {
        state.criteria.add(sample);
      }
    }
    _persist();
  }

  void setShowCriteriaRow(bool show) {
    state.settings.showCriteriaRow = show;
    _persist();
  }

  void setShowAvatarsInGrid(bool show) {
    state.settings.showAvatarsInGrid = show;
    _persist();
  }

  GradeMod? gradeModFor(String activityId, String studentId) =>
      yearData.gradeMods['$activityId|$studentId'];

  String gradeNoteFor(String activityId, String studentId) =>
      yearData.gradeNotes['$activityId|$studentId'] ??
      yearData.gradeMods['$activityId|$studentId']?.note ??
      '';

  void setGradeNote(String activityId, String studentId, String note) {
    final key = '$activityId|$studentId';
    final clean = note.trim();
    if (clean.isEmpty) {
      yearData.gradeNotes.remove(key);
    } else {
      yearData.gradeNotes[key] = clean;
    }
    _persist();
  }

  String periodCommentFor(String courseId, int p, String studentId) =>
      yearData.periodComments['$courseId|$p|$studentId'] ?? '';

  void setPeriodComment(
    String courseId,
    int p,
    String studentId,
    String text,
  ) {
    final key = '$courseId|$p|$studentId';
    final clean = text.trim();
    if (clean.isEmpty) {
      yearData.periodComments.remove(key);
    } else {
      yearData.periodComments[key] = clean;
    }
    _persist();
  }

  double? setGradeWithMode({
    required String activityId,
    required String studentId,
    required double? note,
    String mode = 'normal', // 'normal' | 'cor' | 'niv'
    String rule = 'replace', // 'replace' | 'avg' | 'cap'
    String obs = '',
  }) {
    final key = '$activityId|$studentId';
    final cleanObs = obs.trim();
    if (cleanObs.isEmpty) {
      yearData.gradeNotes.remove(key);
    } else {
      yearData.gradeNotes[key] = cleanObs;
    }

    if (note == null) {
      yearData.gradeMods.remove(key);
      setGrade(activityId, studentId, null);
      return null;
    }

    if (mode == 'normal') {
      yearData.gradeMods.remove(key);
      setGrade(activityId, studentId, note);
      return note;
    }

    final existingMod = yearData.gradeMods[key];
    final prev = existingMod?.prev ?? yearData.grades[key];
    final minG = state.settings.scale.minGrade;
    final maxG = state.settings.scale.maxGrade;
    double finalScore = note;

    if (mode == 'niv') {
      if (rule == 'avg' && prev != null) {
        finalScore = (((prev + note) / 2.0) * 10).round() / 10.0;
      } else if (rule == 'cap') {
        final capped = note.clamp(minG, state.settings.pass);
        finalScore = (prev != null && prev > capped) ? prev : capped;
      }
      finalScore = finalScore.clamp(minG, maxG);
    }

    yearData.gradeMods[key] = GradeMod(
      kind: mode == 'niv' ? 'niv' : 'cor',
      prev: prev,
      raw: note,
      rule: mode == 'niv' ? rule : 'replace',
      date: GradeCalculator.todayIso(),
      note: cleanObs,
    );
    setGrade(activityId, studentId, finalScore);
    return finalScore;
  }

  void setGrade(String activityId, String studentId, double? note) {
    final key = '$activityId|$studentId';
    if (note == null) {
      yearData.grades.remove(key);
      dropNotices({'nota'}, studentId, activityId: activityId);
    } else {
      yearData.grades[key] = note;
      yearData.missing.remove(key);
      dropNotices({'tarea'}, studentId, activityId: activityId);
      if (note < state.settings.pass) {
        queueNotice('nota', studentId,
            date: GradeCalculator.todayIso(), activityId: activityId);
      } else {
        dropNotices({'nota'}, studentId, activityId: activityId);
      }
    }
    _persist();
  }

  void toggleMissing(String activityId, String studentId) {
    final key = '$activityId|$studentId';
    if (yearData.missing[key] == true) {
      yearData.missing.remove(key);
      dropNotices({'tarea'}, studentId, activityId: activityId);
    } else {
      yearData.missing[key] = true;
      yearData.grades.remove(key);
      dropNotices({'nota'}, studentId, activityId: activityId);
      queueNotice('tarea', studentId,
          date: GradeCalculator.todayIso(), activityId: activityId);
    }
    _persist();
  }

  void toggleAbsent(Activity act, String studentId) {
    final key = '${act.id}|$studentId';
    final auto = GradeCalculator.absAuto(yearData, act, studentId);
    final want = !GradeCalculator.absInfo(yearData, act, studentId).isAbsent;
    if (want == auto) {
      yearData.absent.remove(key);
    } else {
      yearData.absent[key] = want ? 1 : 0;
    }
    _persist();
  }

  void setExemption(
    String activityId,
    String studentId,
    String reason,
    String note,
  ) {
    yearData.exempt['$activityId|$studentId'] = Exemption(
      reason: reason,
      note: note.trim(),
      date: GradeCalculator.todayIso(),
    );
    _persist();
  }

  void clearExemption(String activityId, String studentId) {
    yearData.exempt.remove('$activityId|$studentId');
    _persist();
  }

  int applyGradeToAll(
    Activity act,
    double note, {
    bool onlyEmpty = true,
    bool skipAbsent = true,
    bool skipMissing = false,
  }) {
    var count = 0;
    for (final s in currentStudents) {
      final key = '${act.id}|${s.id}';
      if (GradeCalculator.exInfo(yearData, act, s.id).isExempt) continue;
      if (onlyEmpty && yearData.grades.containsKey(key)) continue;
      if (skipAbsent && GradeCalculator.absInfo(yearData, act, s.id).isAbsent) {
        continue;
      }
      if (skipMissing &&
          yearData.missing[key] == true &&
          !yearData.grades.containsKey(key)) {
        continue;
      }
      yearData.grades[key] = note;
      yearData.missing.remove(key);
      count++;
    }
    _persist();
    return count;
  }

  void addRecovery({
    required String studentId,
    required String type,
    required double prev,
    required double nueva,
    required String rule,
    String obs = '',
  }) {
    yearData.recoveries.add(Recovery(
      id: genUid(),
      studentId: studentId,
      period: period,
      type: type,
      prev: prev,
      nueva: nueva,
      rule: rule,
      obs: obs.trim(),
      date: GradeCalculator.todayIso(),
    ));
    _persist();
  }

  void deleteRecovery(String id) {
    yearData.recoveries.removeWhere((r) => r.id == id);
    _persist();
  }

  Activity? ensureTodayParticipationActivity({String? catId}) {
    final c = currentCourse;
    if (c == null) return null;
    final cats = currentCategories;
    if (cats.isEmpty) return null;
    final targetCat = catId != null && cats.any((k) => k.id == catId)
        ? cats.firstWhere((k) => k.id == catId)
        : cats.firstWhere(
            (k) => k.name.toLowerCase().contains('particip'),
            orElse: () => cats.first,
          );
    final today = GradeCalculator.todayIso();
    for (final a in yearData.activities) {
      if (a.courseId == c.id &&
          a.catId == targetCat.id &&
          a.period == period &&
          a.date == today &&
          a.name == 'Participación') {
        return a;
      }
    }
    final created = Activity(
      id: genUid(),
      courseId: c.id,
      catId: targetCat.id,
      period: period,
      name: 'Participación',
      date: today,
    );
    yearData.activities.add(created);
    return created;
  }

  Activity? findTodayParticipationActivity({String? catId}) {
    final c = currentCourse;
    if (c == null) return null;
    final cats = currentCategories;
    if (cats.isEmpty) return null;
    final targetCat = catId != null && cats.any((k) => k.id == catId)
        ? cats.firstWhere((k) => k.id == catId)
        : cats.firstWhere(
            (k) => k.name.toLowerCase().contains('particip'),
            orElse: () => cats.first,
          );
    final today = GradeCalculator.todayIso();
    for (final a in yearData.activities) {
      if (a.courseId == c.id &&
          a.catId == targetCat.id &&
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
    dropNotices({'ret', 'aus', 'eva'}, studentId, date: dt);
    if (next == 'R') queueNotice('ret', studentId, date: dt);
    if (next == 'A') queueNotice('aus', studentId, date: dt);
    if (next == 'E') queueNotice('eva', studentId, date: dt);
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
    dropNotices({'ret', 'aus', 'eva'}, studentId, date: selectedDate);
    if (next == 'R') queueNotice('ret', studentId, date: selectedDate);
    if (next == 'A') queueNotice('aus', studentId, date: selectedDate);
    if (next == 'E') queueNotice('eva', studentId, date: selectedDate);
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
    final nextUni = !cur.uniform;
    byDate[studentId] = cur.copyWith(uniform: nextUni);
    dropNotices({'uni'}, studentId, date: selectedDate);
    if (nextUni) queueNotice('uni', studentId, date: selectedDate);
    _persist();
  }

  void setUniformNote(String studentId, String note) {
    final c = currentCourse;
    if (c == null) return;
    final byCourse = yearData.att.putIfAbsent(c.id, () => {});
    final byDate = byCourse.putIfAbsent(selectedDate, () => {});
    final cur = byDate[studentId] ?? const AttendanceEntry();
    byDate[studentId] = cur.copyWith(uniformNote: note.trim());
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
    bool queueGuardianNotice = false,
  }) {
    final c = currentCourse;
    if (c == null) return;
    final obs = Observation(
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
    );
    yearData.obs.add(obs);
    if (queueGuardianNotice) {
      queueNotice('obs', studentId, date: obs.date, obsId: obs.id);
    }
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

  // ---------- Plano del aula (Salón + Laboratorios) y grupos ----------
  List<String?> salonLayout() {
    final c = currentCourse;
    if (c == null) return const [];
    final students = currentStudents;
    final ids = students.map((s) => s.id).toSet();
    final cols = state.settings.salonCols;
    final total =
        students.isEmpty ? cols : ((students.length + cols - 1) ~/ cols) * cols;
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
        return GradeCalculator.sortKey(a, state.settings)
            .compareTo(GradeCalculator.sortKey(b, state.settings));
      });
    }
    final cols = state.settings.salonCols;
    final total =
        students.isEmpty ? cols : ((students.length + cols - 1) ~/ cols) * cols;
    final arr = List<String?>.filled(total, null);
    for (var i = 0; i < students.length; i++) {
      arr[i] = students[i].id;
    }
    yearData.layouts['${c.id}|salon'] = arr;
    _persist();
  }

  void selectLab(String labId) {
    selectedLabId = labId;
    notifyListeners();
  }

  void addLab() {
    final lab = LabConfig(
      id: genUid(),
      name: 'Laboratorio ${state.labs.length + 1}',
      mesas: 8,
      puestos: 6,
    );
    state.labs.add(lab);
    selectedLabId = lab.id;
    _persist();
  }

  void renameLab(String name) {
    final lab = currentLab;
    if (lab == null) return;
    lab.name = name.trim().isEmpty ? 'Laboratorio' : name.trim();
    _persist();
  }

  void changeLabTables(int delta) {
    final lab = currentLab;
    if (lab == null) return;
    lab.mesas = (lab.mesas + delta).clamp(1, 30);
    lab.fix();
    _persist();
  }

  void changeLabDefaultChairs(int delta) {
    final lab = currentLab;
    if (lab == null) return;
    lab.puestos = (lab.puestos + delta).clamp(1, LabConfig.stride);
    lab.sillas = List<int>.filled(lab.mesas, lab.puestos);
    _persist();
  }

  void changeLabTableChairs(int tableIndex, int delta) {
    final lab = currentLab;
    if (lab == null || tableIndex < 0 || tableIndex >= lab.sillas.length) return;
    lab.sillas[tableIndex] =
        (lab.sillas[tableIndex] + delta).clamp(1, LabConfig.stride);
    _persist();
  }

  void deleteCurrentLab() {
    final lab = currentLab;
    if (lab == null || state.labs.length <= 1) return;
    state.labs.removeWhere((l) => l.id == lab.id);
    yearData.layouts.removeWhere((k, _) => k.endsWith('|lab2|${lab.id}'));
    selectedLabId = state.labs.first.id;
    _persist();
  }

  List<int> _labAllowedSlots(LabConfig lab) {
    lab.fix();
    final allowed = <int>[];
    for (var m = 0; m < lab.mesas; m++) {
      for (var p = 0; p < lab.sillas[m]; p++) {
        allowed.add(m * LabConfig.stride + p);
      }
    }
    return allowed;
  }

  List<String?> labLayout(LabConfig lab) {
    final c = currentCourse;
    if (c == null) return const [];
    lab.fix();
    final students = currentStudents;
    final ids = students.map((s) => s.id).toSet();
    final allowed = _labAllowedSlots(lab);
    final allowedSet = allowed.toSet();
    final total = lab.mesas * LabConfig.stride;
    final key = '${c.id}|lab2|${lab.id}';
    final raw = yearData.layouts[key] ?? <String?>[];
    final seen = <String>{};
    final out = List<String?>.filled(total, null);
    for (var i = 0; i < total && i < raw.length; i++) {
      final sid = raw[i];
      if (sid != null &&
          allowedSet.contains(i) &&
          ids.contains(sid) &&
          !seen.contains(sid)) {
        out[i] = sid;
        seen.add(sid);
      }
    }
    for (final s in students) {
      if (!seen.contains(s.id)) {
        final open = allowed.where((j) => out[j] == null);
        if (open.isNotEmpty) {
          out[open.first] = s.id;
          seen.add(s.id);
        }
      }
    }
    yearData.layouts[key] = out;
    return out;
  }

  void swapLabSeats(LabConfig lab, int i, int j) {
    final c = currentCourse;
    if (c == null || i == j) return;
    final arr = List<String?>.from(labLayout(lab));
    if (i < 0 || j < 0 || i >= arr.length || j >= arr.length) return;
    final tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
    yearData.layouts['${c.id}|lab2|${lab.id}'] = arr;
    _persist();
  }

  void reorderLabSeats(LabConfig lab, String mode) {
    final c = currentCourse;
    if (c == null) return;
    final students = List<Student>.from(currentStudents);
    if (mode == 'shuffle') {
      students.shuffle();
    } else if (mode == 'pref') {
      students.sort((a, b) {
        if (a.pref != b.pref) return a.pref ? -1 : 1;
        return GradeCalculator.sortKey(a, state.settings)
            .compareTo(GradeCalculator.sortKey(b, state.settings));
      });
    }
    final allowed = _labAllowedSlots(lab);
    final arr = List<String?>.filled(lab.mesas * LabConfig.stride, null);
    for (var k = 0; k < students.length && k < allowed.length; k++) {
      arr[allowed[k]] = students[k].id;
    }
    yearData.layouts['${c.id}|lab2|${lab.id}'] = arr;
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
    LabConfig? lab,
  }) {
    final c = currentCourse;
    if (c == null) return;
    final pool = currentStudents.where((s) {
      if (!onlyPresentToday) return true;
      final st = attendanceOf(s.id).status;
      return st != 'A' && st != 'E';
    }).toList();
    final List<List<String>> teams;
    if (mode == 'lab' && lab != null) {
      teams = GradeCalculator.buildLabTableTeams(
        lab: lab,
        labLayout: labLayout(lab),
        pool: pool,
      );
    } else {
      teams = GradeCalculator.buildTeams(
        yearData: yearData,
        courseId: c.id,
        period: period,
        pool: pool,
        mode: mode,
        value: value,
        strategy: strategy,
        passMark: state.settings.pass,
        absMin: state.settings.absMin,
        currentLayout: lab != null ? labLayout(lab) : salonLayout(),
      );
    }
    if (teams.isEmpty) return;
    yearData.groups[c.id] = CourseGroups(
      ts: DateTime.now().millisecondsSinceEpoch,
      mode: mode,
      strat: mode == 'lab' && lab != null ? 'lab' : strategy,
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

  void applyTeamsToLayout({LabConfig? lab}) {
    final c = currentCourse;
    final g = currentGroups;
    if (c == null || g == null) return;
    if (lab != null) {
      lab.fix();
      final arr = List<String?>.filled(lab.mesas * LabConfig.stride, null);
      final placed = <String>{};
      final overflow = <String>[];
      for (var ti = 0; ti < g.teams.length; ti++) {
        final team = g.teams[ti];
        var idx = 0;
        if (ti < lab.mesas) {
          for (var p = 0; p < lab.sillas[ti] && idx < team.length; p++) {
            arr[ti * LabConfig.stride + p] = team[idx];
            placed.add(team[idx]);
            idx++;
          }
        }
        while (idx < team.length) {
          overflow.add(team[idx++]);
        }
      }
      final allowed = _labAllowedSlots(lab);
      final rest = [
        ...overflow,
        ...currentStudents
            .map((s) => s.id)
            .where((id) => !placed.contains(id) && !overflow.contains(id)),
      ];
      for (final id in rest) {
        final open = allowed.where((j) => arr[j] == null);
        if (open.isNotEmpty) arr[open.first] = id;
      }
      yearData.layouts['${c.id}|lab2|${lab.id}'] = arr;
      _persist();
      return;
    }

    final grouped = g.teams.expand((t) => t).toList();
    final groupedSet = grouped.toSet();
    final rest = currentStudents
        .map((s) => s.id)
        .where((id) => !groupedSet.contains(id))
        .toList();
    final order = [...grouped, ...rest];
    final cols = state.settings.salonCols;
    final total =
        order.isEmpty ? cols : ((order.length + cols - 1) ~/ cols) * cols;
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
    Activity? targetActivity,
  }) {
    final g = currentGroups;
    if (g == null || teamNotes.isEmpty) return 0;
    final act = targetActivity ?? ensureTodayParticipationActivity();
    if (act == null) return 0;
    var count = 0;
    teamNotes.forEach((ti, note) {
      if (ti >= 0 && ti < g.teams.length) {
        for (final sid in g.teams[ti]) {
          if (GradeCalculator.exInfo(yearData, act, sid).isExempt) continue;
          if (skipAbsentToday) {
            final st = attendanceOf(sid).status;
            if (st == 'A' || st == 'E') continue;
          }
          yearData.grades['${act.id}|$sid'] = note;
          yearData.missing.remove('${act.id}|$sid');
          count++;
        }
      }
    });
    _persist();
    return count;
  }

  // ---------- Horario docente ----------
  static int timeToMin(String hhmm) {
    final parts = hhmm.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return h * 60 + m;
  }

  List<ScheduleBlock> blocksForDay(int day) {
    final list = yearData.sched.where((b) => b.day == day).toList()
      ..sort((a, b) => timeToMin(a.start).compareTo(timeToMin(b.start)));
    return list;
  }

  int weeklyScheduleMinutes() {
    var total = 0;
    for (final b in yearData.sched) {
      final d = timeToMin(b.end) - timeToMin(b.start);
      if (d > 0) total += d;
    }
    return total;
  }

  ScheduleBlock? scheduleOverlap(
    int day,
    String start,
    String end, {
    String? excludeId,
  }) {
    final s = timeToMin(start);
    final e = timeToMin(end);
    for (final b in yearData.sched) {
      if (b.day == day && b.id != excludeId) {
        if (s < timeToMin(b.end) && e > timeToMin(b.start)) return b;
      }
    }
    return null;
  }

  ({ScheduleBlock block, bool isNow, int minutes})? currentOrNextClass([
    DateTime? now,
  ]) {
    final dt = now ?? DateTime.now();
    final day = dt.weekday; // 1=Mon .. 7=Sun
    if (day < 1 || day > 6) return null;
    final m = dt.hour * 60 + dt.minute;
    final list = blocksForDay(day);
    for (final b in list) {
      final s = timeToMin(b.start);
      final e = timeToMin(b.end);
      if (s <= m && m < e) {
        return (block: b, isNow: true, minutes: e - m);
      }
    }
    for (final b in list) {
      final s = timeToMin(b.start);
      if (s > m) {
        return (block: b, isNow: false, minutes: s - m);
      }
    }
    return null;
  }

  String? saveScheduleBlocks({
    String? existingId,
    required List<int> days,
    required String start,
    required String end,
    required String courseId,
    String subject = '',
    String room = '',
  }) {
    if (timeToMin(end) <= timeToMin(start)) {
      return 'La hora de fin debe ser posterior a la hora de inicio.';
    }
    for (final dy in days) {
      final ov = scheduleOverlap(dy, start, end, excludeId: existingId);
      if (ov != null) {
        return 'Se cruza con otra clase (${ov.start}–${ov.end}) ese día.';
      }
    }
    if (existingId != null) {
      final idx = yearData.sched.indexWhere((b) => b.id == existingId);
      if (idx >= 0) {
        yearData.sched[idx] = yearData.sched[idx].copyWith(
          day: days.first,
          start: start,
          end: end,
          courseId: courseId,
          subject: subject.trim(),
          room: room.trim(),
        );
      }
    } else {
      for (final dy in days) {
        yearData.sched.add(ScheduleBlock(
          id: genUid(),
          day: dy,
          start: start,
          end: end,
          courseId: courseId,
          subject: subject.trim(),
          room: room.trim(),
        ));
      }
    }
    _persist();
    return null;
  }

  void deleteScheduleBlock(String id) {
    yearData.sched.removeWhere((b) => b.id == id);
    _persist();
  }

  // ---------- Planeación de clases ----------
  void addPlanItems({
    required List<String> courseIds,
    required String title,
    required String kind,
    String date = '',
    String desc = '',
    String link = '',
    bool createGradedActivity = false,
  }) {
    final targets = courseIds.isEmpty ? [''] : courseIds;
    final nowTs = DateTime.now().millisecondsSinceEpoch;
    for (final cid in targets) {
      var actId = '';
      if (createGradedActivity && cid.isNotEmpty) {
        final cats = yearData.categories[cid] ?? const <GradeCategory>[];
        if (cats.isNotEmpty) {
          final dt = date.isEmpty ? GradeCalculator.todayIso() : date;
          final p = GradeCalculator.periodOf(dt, state.settings);
          final act = Activity(
            id: genUid(),
            courseId: cid,
            catId: cats.first.id,
            period: p,
            name: title.trim(),
            date: dt,
          );
          yearData.activities.add(act);
          actId = act.id;
        }
      }
      yearData.plan.add(PlanItem(
        id: genUid(),
        courseId: cid,
        title: title.trim(),
        kind: kind,
        date: date,
        desc: desc.trim(),
        link: link.trim(),
        actId: actId,
        created: nowTs,
      ));
    }
    _persist();
  }

  void updatePlanItem(PlanItem updated) {
    final idx = yearData.plan.indexWhere((q) => q.id == updated.id);
    if (idx < 0) return;
    yearData.plan[idx] = updated;
    _persist();
  }

  void togglePlanDone(String id) {
    final idx = yearData.plan.indexWhere((q) => q.id == id);
    if (idx < 0) return;
    yearData.plan[idx] =
        yearData.plan[idx].copyWith(done: !yearData.plan[idx].done);
    _persist();
  }

  void deletePlanItem(String id) {
    yearData.plan.removeWhere((q) => q.id == id);
    _persist();
  }

  // ---------- Avisos y plantillas a acudientes ----------
  List<PendingNotice> get pendingNotices {
    final validIds = yearData.students.map((s) => s.id).toSet();
    return yearData.avisos
        .where((a) => !a.sent && validIds.contains(a.studentId))
        .toList();
  }

  void queueNotice(
    String event,
    String studentId, {
    String date = '',
    String activityId = '',
    String obsId = '',
  }) {
    if (state.settings.avisosCfg[event] != true) return;
    Student? stu;
    for (final s in yearData.students) {
      if (s.id == studentId) {
        stu = s;
        break;
      }
    }
    if (stu == null) return;
    final key = '$event|$studentId|$date|${activityId.isNotEmpty ? activityId : obsId}';
    if (yearData.avisos.any((a) => a.key == key && !a.sent)) return;
    yearData.avisos.add(PendingNotice(
      id: genUid(),
      key: key,
      event: event,
      studentId: studentId,
      courseId: stu.courseId,
      ts: DateTime.now().millisecondsSinceEpoch,
      date: date,
      activityId: activityId,
      obsId: obsId,
    ));
  }

  void dropNotices(
    Set<String> events,
    String studentId, {
    String? date,
    String? activityId,
  }) {
    yearData.avisos.removeWhere((a) =>
        !a.sent &&
        events.contains(a.event) &&
        a.studentId == studentId &&
        (date == null || a.date == date) &&
        (activityId == null || a.activityId == activityId));
  }

  void markNoticeSent(String id) {
    final idx = yearData.avisos.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    yearData.avisos[idx] = yearData.avisos[idx].copyWith(sent: true);
    _persist();
  }

  void dismissNotice(String id) {
    yearData.avisos.removeWhere((a) => a.id == id);
    _persist();
  }

  void setNoticeEnabled(String event, bool enabled) {
    state.settings.avisosCfg[event] = enabled;
    _persist();
  }

  void setTemplate(String key, String text) {
    state.templates[key] = text;
    _persist();
  }

  void resetTemplate(String key) {
    state.templates.remove(key);
    _persist();
  }

  void setPdfObs(String text) {
    state.settings.pdfObs = text;
    _persist();
  }

  // ---------- Diario de clase ----------
  List<ClassJournalEntry> journalEntries({String? courseId, int? periodFilter}) {
    final list = yearData.journal.where((e) {
      if (courseId != null && courseId.isNotEmpty && e.courseId != courseId) {
        return false;
      }
      if (periodFilter != null && periodFilter > 0 && e.period != periodFilter) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.ts.compareTo(a.ts);
      });
    return list;
  }

  void saveJournalEntry(ClassJournalEntry entry) {
    final idx = yearData.journal.indexWhere((e) => e.id == entry.id);
    if (idx < 0) {
      yearData.journal.add(entry);
    } else {
      yearData.journal[idx] = entry;
    }
    _persist();
  }

  void deleteJournalEntry(String id) {
    yearData.journal.removeWhere((e) => e.id == id);
    _persist();
  }

  String plannerSummaryForDate(String courseId, String dateIso) {
    final items = yearData.plan
        .where((p) => p.courseId == courseId && p.date == dateIso)
        .toList();
    if (items.isEmpty) return '';
    return items
        .map((p) => p.desc.trim().isEmpty ? p.title : '${p.title}: ${p.desc.trim()}')
        .join('\n');
  }

  // ---------- Festivos y días inhábiles ----------
  HolidayEntry? holidayForDate(String iso) =>
      GradeCalculator.holidayForDate(yearData, iso);

  List<HolidayEntry> get sortedHolidays {
    final list = List<HolidayEntry>.from(yearData.holidays)
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  void saveHoliday(HolidayEntry h) {
    final idx = yearData.holidays.indexWhere((e) => e.date == h.date);
    if (idx < 0) {
      yearData.holidays.add(h);
    } else {
      yearData.holidays[idx] = h;
    }
    _persist();
  }

  int addHolidayRange(String startIso, String endIso, String name, String kind) {
    final s = DateTime.tryParse(startIso);
    final e = DateTime.tryParse(endIso);
    if (s == null || e == null || e.isBefore(s)) return 0;
    final cleanName = name.trim().isEmpty ? 'Receso académico' : name.trim();
    var added = 0;
    var cur = s;
    while (!cur.isAfter(e) && added < 90) {
      final iso = GradeCalculator.todayIso(cur);
      final idx = yearData.holidays.indexWhere((h) => h.date == iso);
      final entry = HolidayEntry(date: iso, name: cleanName, kind: kind);
      if (idx < 0) {
        yearData.holidays.add(entry);
      } else {
        yearData.holidays[idx] = entry;
      }
      added++;
      cur = cur.add(const Duration(days: 1));
    }
    if (added > 0) _persist();
    return added;
  }

  void deleteHoliday(String dateIso) {
    yearData.holidays.removeWhere((h) => h.date == dateIso);
    _persist();
  }

  int preloadColombianHolidays() {
    final yr = int.tryParse(state.year) ?? DateTime.now().year;
    final existing = yearData.holidays.map((h) => h.date).toSet();
    var added = 0;
    for (final h in GradeCalculator.colombianHolidays(yr)) {
      if (!existing.contains(h.date)) {
        yearData.holidays.add(h);
        added++;
      }
    }
    if (added > 0) _persist();
    return added;
  }

  // ---------- Fotos de perfil y adjuntos (locales + Drive opcional) ----------
  Student? studentById(String id) {
    for (final s in yearData.students) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<bool> pickAndSetStudentPhoto(String studentId) async {
    final s = studentById(studentId);
    if (s == null) return false;
    final file = await fs.openFile(
      acceptedTypeGroups: Platform.isAndroid
          ? const []
          : const [
              fs.XTypeGroup(
                label: 'Imágenes',
                extensions: ['jpg', 'jpeg', 'png', 'webp'],
                mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
              ),
            ],
    );
    if (file == null) return false;
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
    final saved = await MediaStorageService.saveAvatarBytes(
      studentId,
      bytes,
      ext: ext,
    );
    updateStudent(s.copyWith(photoFile: saved, photoDriveId: ''));
    return true;
  }

  Future<void> removeStudentPhoto(String studentId) async {
    final s = studentById(studentId);
    if (s == null) return;
    if (s.photoFile.isNotEmpty) {
      await MediaStorageService.deleteAvatar(s.photoFile);
    }
    updateStudent(s.copyWith(photoFile: '', photoDriveId: ''));
  }

  Future<bool> uploadStudentPhotoToDrive(String studentId) async {
    if (!syncAuth.isConnected) return false;
    final s = studentById(studentId);
    if (s == null || s.photoFile.isEmpty) return false;
    final f = await MediaStorageService.avatarFile(s.photoFile);
    if (!await f.exists()) return false;
    final bytes = await f.readAsBytes();
    final driveId = await DriveSyncService.uploadMediaFile(
      auth: syncAuth,
      meta: syncMeta,
      remoteName: 'avatar_${s.photoFile}',
      bytes: bytes,
      mimeType: MediaStorageService.guessMimeType(s.photoFile),
      existingFileId: s.photoDriveId.isEmpty ? null : s.photoDriveId,
    );
    updateStudent(s.copyWith(photoDriveId: driveId));
    await _persistSync();
    return true;
  }

  Future<bool> downloadStudentPhotoFromDrive(String studentId) async {
    if (!syncAuth.isConnected) return false;
    final s = studentById(studentId);
    if (s == null || s.photoDriveId.isEmpty) return false;
    final bytes = await DriveSyncService.downloadMediaFile(
      auth: syncAuth,
      meta: syncMeta,
      driveFileId: s.photoDriveId,
    );
    final ext = s.photoFile.contains('.') ? s.photoFile.split('.').last : 'jpg';
    final saved = await MediaStorageService.saveAvatarBytes(
      studentId,
      bytes,
      ext: ext,
    );
    if (saved != s.photoFile) {
      updateStudent(s.copyWith(photoFile: saved));
    } else {
      notifyListeners();
    }
    return true;
  }

  Future<StudentAttachment?> pickAndAddStudentAttachment(
    String studentId, {
    required String title,
    String kind = 'evidencia',
  }) async {
    final s = studentById(studentId);
    if (s == null) return null;
    final file = await fs.openFile(
      acceptedTypeGroups: Platform.isAndroid
          ? const []
          : const [
              fs.XTypeGroup(
                label: 'Documentos e imágenes',
                extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'txt', 'docx'],
              ),
            ],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final saved = await MediaStorageService.saveAttachmentBytes(
      studentId,
      file.name,
      bytes,
    );
    final att = StudentAttachment(
      id: genUid(),
      title: title.trim().isEmpty ? file.name : title.trim(),
      kind: kind,
      fileName: saved,
      date: GradeCalculator.todayIso(),
    );
    updateStudent(s.copyWith(attachments: [att, ...s.attachments]));
    return att;
  }

  Future<void> deleteStudentAttachment(String studentId, String attId) async {
    final s = studentById(studentId);
    if (s == null) return;
    final target = s.attachments.where((a) => a.id == attId);
    if (target.isNotEmpty) {
      await MediaStorageService.deleteAttachment(studentId, target.first.fileName);
    }
    updateStudent(
      s.copyWith(
        attachments: s.attachments.where((a) => a.id != attId).toList(),
      ),
    );
  }

  Future<bool> uploadAttachmentToDrive(String studentId, String attId) async {
    if (!syncAuth.isConnected) return false;
    final s = studentById(studentId);
    if (s == null) return false;
    final idx = s.attachments.indexWhere((a) => a.id == attId);
    if (idx < 0) return false;
    final att = s.attachments[idx];
    final f = await MediaStorageService.attachmentFile(studentId, att.fileName);
    if (!await f.exists()) return false;
    final bytes = await f.readAsBytes();
    final driveId = await DriveSyncService.uploadMediaFile(
      auth: syncAuth,
      meta: syncMeta,
      remoteName: 'att_${studentId}_${att.fileName}',
      bytes: bytes,
      mimeType: MediaStorageService.guessMimeType(att.fileName),
      existingFileId: att.driveFileId.isEmpty ? null : att.driveFileId,
    );
    final updatedList = List<StudentAttachment>.from(s.attachments);
    updatedList[idx] = att.copyWith(driveFileId: driveId);
    updateStudent(s.copyWith(attachments: updatedList));
    await _persistSync();
    return true;
  }

  Future<File?> downloadAttachmentFromDrive(
    String studentId,
    String attId,
  ) async {
    if (!syncAuth.isConnected) return null;
    final s = studentById(studentId);
    if (s == null) return null;
    final matches = s.attachments.where((a) => a.id == attId);
    if (matches.isEmpty || matches.first.driveFileId.isEmpty) return null;
    final att = matches.first;
    final bytes = await DriveSyncService.downloadMediaFile(
      auth: syncAuth,
      meta: syncMeta,
      driveFileId: att.driveFileId,
    );
    await MediaStorageService.saveAttachmentBytes(
      studentId,
      att.fileName,
      bytes,
      customFileName: att.fileName,
    );
    notifyListeners();
    return MediaStorageService.attachmentFile(studentId, att.fileName);
  }

  /// Sincroniza opcionalmente (a petición del docente) fotos y adjuntos con Google Drive
  /// para compartirlos entre equipos: sube los archivos locales sin driveId y descarga
  /// los que tienen driveId pero no existen localmente.
  Future<({int uploaded, int downloaded})> syncMediaWithDrive() async {
    if (!syncAuth.isConnected) return (uploaded: 0, downloaded: 0);
    var up = 0;
    var down = 0;
    for (final s in List<Student>.from(yearData.students)) {
      if (s.photoFile.isNotEmpty) {
        final f = await MediaStorageService.avatarFile(s.photoFile);
        final exists = await f.exists();
        if (exists && s.photoDriveId.isEmpty) {
          if (await uploadStudentPhotoToDrive(s.id)) up++;
        } else if (!exists && s.photoDriveId.isNotEmpty) {
          if (await downloadStudentPhotoFromDrive(s.id)) down++;
        }
      }
      final refreshed = studentById(s.id);
      if (refreshed == null) continue;
      for (final att in List<StudentAttachment>.from(refreshed.attachments)) {
        final f = await MediaStorageService.attachmentFile(s.id, att.fileName);
        final exists = await f.exists();
        if (exists && att.driveFileId.isEmpty) {
          if (await uploadAttachmentToDrive(s.id, att.id)) up++;
        } else if (!exists && att.driveFileId.isNotEmpty) {
          if (await downloadAttachmentFromDrive(s.id, att.id) != null) down++;
        }
      }
    }
    return (uploaded: up, downloaded: down);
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
