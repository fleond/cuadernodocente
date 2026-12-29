import 'dart:math';

String genUid() {
  final r = Random();
  final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final suffix = r.nextInt(1679616).toRadixString(36).padLeft(4, '0');
  return '$ts$suffix';
}

class Guardian {
  final String name;
  final String rel;
  final String phone;
  final String email;

  const Guardian({
    this.name = '',
    this.rel = '',
    this.phone = '',
    this.email = '',
  });

  factory Guardian.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const Guardian();
    return Guardian(
      name: (j['name'] ?? '').toString(),
      rel: (j['rel'] ?? '').toString(),
      phone: (j['phone'] ?? '').toString(),
      email: (j['email'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'rel': rel,
        'phone': phone,
        'email': email,
      };
}

class Course {
  final String id;
  final String name;
  final String subject;

  const Course({
    required this.id,
    required this.name,
    this.subject = '',
  });

  Course copyWith({String? name, String? subject}) => Course(
        id: id,
        name: name ?? this.name,
        subject: subject ?? this.subject,
      );

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: (j['id'] ?? genUid()).toString(),
        name: (j['name'] ?? 'Curso').toString(),
        subject: (j['subject'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'subject': subject};
}

class StudentAttachment {
  final String id;
  final String title;
  final String kind; // excusa | evidencia | acta | otro
  final String fileName; // archivo local dentro de attachments/<studentId>/
  final String date;
  final String driveFileId; // opcional si se sube a Google Drive

  const StudentAttachment({
    required this.id,
    required this.title,
    this.kind = 'evidencia',
    required this.fileName,
    this.date = '',
    this.driveFileId = '',
  });

  StudentAttachment copyWith({
    String? title,
    String? kind,
    String? fileName,
    String? date,
    String? driveFileId,
  }) =>
      StudentAttachment(
        id: id,
        title: title ?? this.title,
        kind: kind ?? this.kind,
        fileName: fileName ?? this.fileName,
        date: date ?? this.date,
        driveFileId: driveFileId ?? this.driveFileId,
      );

  factory StudentAttachment.fromJson(Map<String, dynamic> j) =>
      StudentAttachment(
        id: (j['id'] ?? genUid()).toString(),
        title: (j['title'] ?? 'Adjunto').toString(),
        kind: (j['kind'] ?? 'evidencia').toString(),
        fileName: (j['file'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
        driveFileId: (j['driveId'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind,
        'file': fileName,
        if (date.isNotEmpty) 'date': date,
        if (driveFileId.isNotEmpty) 'driveId': driveFileId,
      };
}

class Student {
  final String id;
  final String courseId;
  final String name;
  final String ap;
  final String doc;
  final bool pref;
  final bool off;
  final String ing;
  final Guardian guardian;
  final String photoFile; // nombre de archivo local en avatars/
  final String photoDriveId; // ID opcional en Google Drive
  final List<StudentAttachment> attachments;

  const Student({
    required this.id,
    required this.courseId,
    required this.name,
    this.ap = '',
    this.doc = '',
    this.pref = false,
    this.off = false,
    this.ing = '',
    this.guardian = const Guardian(),
    this.photoFile = '',
    this.photoDriveId = '',
    this.attachments = const [],
  });

  String get shortName {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length > 1 && parts.last.isNotEmpty) {
      return '${parts.first} ${parts.last[0]}.';
    }
    return parts.isNotEmpty ? parts.first : name;
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final ini = parts.take(2).map((w) => w[0].toUpperCase()).join();
    return ini.isEmpty ? 'E' : ini;
  }

  Student copyWith({
    String? courseId,
    String? name,
    String? ap,
    String? doc,
    bool? pref,
    bool? off,
    String? ing,
    Guardian? guardian,
    String? photoFile,
    String? photoDriveId,
    List<StudentAttachment>? attachments,
  }) =>
      Student(
        id: id,
        courseId: courseId ?? this.courseId,
        name: name ?? this.name,
        ap: ap ?? this.ap,
        doc: doc ?? this.doc,
        pref: pref ?? this.pref,
        off: off ?? this.off,
        ing: ing ?? this.ing,
        guardian: guardian ?? this.guardian,
        photoFile: photoFile ?? this.photoFile,
        photoDriveId: photoDriveId ?? this.photoDriveId,
        attachments: attachments ?? this.attachments,
      );

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        id: (j['id'] ?? genUid()).toString(),
        courseId: (j['courseId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        ap: (j['ap'] ?? '').toString(),
        doc: (j['doc'] ?? '').toString(),
        pref: j['pref'] == true,
        off: j['off'] == true,
        ing: (j['ing'] ?? '').toString(),
        guardian: Guardian.fromJson(
          j['g'] is Map ? Map<String, dynamic>.from(j['g'] as Map) : null,
        ),
        photoFile: (j['pf'] ?? '').toString(),
        photoDriveId: (j['pd'] ?? '').toString(),
        attachments: (j['att'] is List)
            ? (j['att'] as List)
                .whereType<Map>()
                .map((e) =>
                    StudentAttachment.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseId': courseId,
        'name': name,
        if (ap.isNotEmpty) 'ap': ap,
        'doc': doc,
        'pref': pref,
        if (off) 'off': true,
        if (ing.isNotEmpty) 'ing': ing,
        'g': guardian.toJson(),
        if (photoFile.isNotEmpty) 'pf': photoFile,
        if (photoDriveId.isNotEmpty) 'pd': photoDriveId,
        if (attachments.isNotEmpty)
          'att': attachments.map((a) => a.toJson()).toList(),
      };
}

class GradeCategory {
  final String id;
  final String name;
  final int pct;

  const GradeCategory({
    required this.id,
    required this.name,
    required this.pct,
  });

  GradeCategory copyWith({String? name, int? pct}) => GradeCategory(
        id: id,
        name: name ?? this.name,
        pct: pct ?? this.pct,
      );

  factory GradeCategory.fromJson(Map<String, dynamic> j) => GradeCategory(
        id: (j['id'] ?? genUid()).toString(),
        name: (j['name'] ?? 'Categoría').toString(),
        pct: (j['pct'] is num) ? (j['pct'] as num).round() : 20,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'pct': pct};
}

class Activity {
  final String id;
  final String courseId;
  final String catId;
  final int period;
  final String name;
  final String date;
  final String rubricId;
  final String kind; // num | count
  final int targetCount; // meta de sellos/entregas cuando kind == 'count'
  final List<String> criteriaIds; // IDs de EvalCriterion vinculados

  const Activity({
    required this.id,
    required this.courseId,
    required this.catId,
    required this.period,
    required this.name,
    required this.date,
    this.rubricId = '',
    this.kind = 'num',
    this.targetCount = 4,
    this.criteriaIds = const [],
  });

  bool get isCount => kind == 'count';

  Activity copyWith({
    String? name,
    String? date,
    String? catId,
    int? period,
    String? rubricId,
    String? kind,
    int? targetCount,
    List<String>? criteriaIds,
  }) =>
      Activity(
        id: id,
        courseId: courseId,
        catId: catId ?? this.catId,
        period: period ?? this.period,
        name: name ?? this.name,
        date: date ?? this.date,
        rubricId: rubricId ?? this.rubricId,
        kind: kind ?? this.kind,
        targetCount: targetCount ?? this.targetCount,
        criteriaIds: criteriaIds ?? this.criteriaIds,
      );

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: (j['id'] ?? genUid()).toString(),
        courseId: (j['courseId'] ?? '').toString(),
        catId: (j['catId'] ?? '').toString(),
        period: (j['period'] is num) ? (j['period'] as num).toInt() : 1,
        name: (j['name'] ?? 'Actividad').toString(),
        date: (j['date'] ?? '').toString(),
        rubricId: (j['rubricId'] ?? '').toString(),
        kind: (j['kind'] == 'count') ? 'count' : 'num',
        targetCount: (j['target'] is num)
            ? (j['target'] as num).toInt().clamp(1, 50)
            : 4,
        criteriaIds: (j['crit'] is List)
            ? (j['crit'] as List).map((e) => e.toString()).toList()
            : const [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseId': courseId,
        'catId': catId,
        'period': period,
        'name': name,
        'date': date,
        if (rubricId.isNotEmpty) 'rubricId': rubricId,
        if (kind == 'count') 'kind': 'count',
        if (kind == 'count') 'target': targetCount,
        if (criteriaIds.isNotEmpty) 'crit': criteriaIds,
      };
}

class EvalCriterion {
  final String id;
  final String code; // ej. DBA 4.2, CEsp 4, CTEM
  final String name;
  final String group; // criterio | especifica | clave
  final String colorHex;

  const EvalCriterion({
    required this.id,
    required this.code,
    required this.name,
    this.group = 'criterio',
    this.colorHex = '#1F4E8C',
  });

  EvalCriterion copyWith({
    String? code,
    String? name,
    String? group,
    String? colorHex,
  }) =>
      EvalCriterion(
        id: id,
        code: code ?? this.code,
        name: name ?? this.name,
        group: group ?? this.group,
        colorHex: colorHex ?? this.colorHex,
      );

  static List<EvalCriterion> sampleCriteria() => [
        EvalCriterion(
          id: genUid(),
          code: 'DBA 1',
          name: 'Comprensión conceptual y argumentación',
          group: 'criterio',
          colorHex: '#1F4E8C',
        ),
        EvalCriterion(
          id: genUid(),
          code: 'DBA 2',
          name: 'Resolución de problemas y procedimiento',
          group: 'criterio',
          colorHex: '#0B6B55',
        ),
        EvalCriterion(
          id: genUid(),
          code: 'CEsp 1',
          name: 'Uso de instrumentos y trabajo experimental',
          group: 'especifica',
          colorHex: '#7C3AED',
        ),
        EvalCriterion(
          id: genUid(),
          code: 'CTEM',
          name: 'Competencia matemática, científica y tecnológica',
          group: 'clave',
          colorHex: '#B45309',
        ),
      ];

  factory EvalCriterion.fromJson(Map<String, dynamic> j) => EvalCriterion(
        id: (j['id'] ?? genUid()).toString(),
        code: (j['code'] ?? 'CR').toString(),
        name: (j['name'] ?? 'Criterio').toString(),
        group: (j['grp'] ?? 'criterio').toString(),
        colorHex: (j['col'] ?? '#1F4E8C').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'grp': group,
        'col': colorHex,
      };
}

class ClassJournalEntry {
  final String id;
  final String courseId;
  final String date; // YYYY-MM-DD
  final int period;
  final String topic; // lo trabajado hoy
  final String pending; // pendientes próxima clase
  final String notes; // observaciones del grupo
  final String status; // hecha | parcial | reprogramada
  final int ts;

  const ClassJournalEntry({
    required this.id,
    required this.courseId,
    required this.date,
    required this.period,
    required this.topic,
    this.pending = '',
    this.notes = '',
    this.status = 'hecha',
    this.ts = 0,
  });

  ClassJournalEntry copyWith({
    String? courseId,
    String? date,
    int? period,
    String? topic,
    String? pending,
    String? notes,
    String? status,
  }) =>
      ClassJournalEntry(
        id: id,
        courseId: courseId ?? this.courseId,
        date: date ?? this.date,
        period: period ?? this.period,
        topic: topic ?? this.topic,
        pending: pending ?? this.pending,
        notes: notes ?? this.notes,
        status: status ?? this.status,
        ts: ts,
      );

  factory ClassJournalEntry.fromJson(Map<String, dynamic> j) =>
      ClassJournalEntry(
        id: (j['id'] ?? genUid()).toString(),
        courseId: (j['cid'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
        period: (j['p'] is num) ? (j['p'] as num).toInt() : 1,
        topic: (j['topic'] ?? '').toString(),
        pending: (j['pend'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        status: (j['st'] ?? 'hecha').toString(),
        ts: (j['ts'] is num) ? (j['ts'] as num).toInt() : 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'cid': courseId,
        'date': date,
        'p': period,
        'topic': topic,
        if (pending.isNotEmpty) 'pend': pending,
        if (notes.isNotEmpty) 'notes': notes,
        'st': status,
        'ts': ts,
      };
}

class HolidayEntry {
  final String date; // YYYY-MM-DD (clave única)
  final String name;
  final String kind; // festivo | receso | institucional

  const HolidayEntry({
    required this.date,
    required this.name,
    this.kind = 'festivo',
  });

  HolidayEntry copyWith({String? name, String? kind}) => HolidayEntry(
        date: date,
        name: name ?? this.name,
        kind: kind ?? this.kind,
      );

  factory HolidayEntry.fromJson(Map<String, dynamic> j) => HolidayEntry(
        date: (j['d'] ?? '').toString(),
        name: (j['n'] ?? 'Día inhábil').toString(),
        kind: (j['k'] ?? 'festivo').toString(),
      );

  Map<String, dynamic> toJson() => {'d': date, 'n': name, 'k': kind};
}

class ScaleLevel {
  final String label;
  final String shortLabel;
  final double minScore;
  final String colorHex;

  const ScaleLevel({
    required this.label,
    required this.shortLabel,
    required this.minScore,
    required this.colorHex,
  });

  ScaleLevel copyWith({
    String? label,
    String? shortLabel,
    double? minScore,
    String? colorHex,
  }) =>
      ScaleLevel(
        label: label ?? this.label,
        shortLabel: shortLabel ?? this.shortLabel,
        minScore: minScore ?? this.minScore,
        colorHex: colorHex ?? this.colorHex,
      );

  factory ScaleLevel.fromJson(Map<String, dynamic> j) => ScaleLevel(
        label: (j['label'] ?? 'Nivel').toString(),
        shortLabel: (j['short'] ?? j['label'] ?? 'Niv.').toString(),
        minScore: (j['min'] is num) ? (j['min'] as num).toDouble() : 1.0,
        colorHex: (j['color'] ?? '#0B6B55').toString(),
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'short': shortLabel,
        'min': minScore,
        'color': colorHex,
      };
}

class PerformanceScale {
  final bool enabled;
  final String presetId; // col_siee | latam_10 | pct_100 | letras | custom
  final double minGrade;
  final double maxGrade;
  final List<ScaleLevel> levels;

  const PerformanceScale({
    this.enabled = true,
    this.presetId = 'col_siee',
    this.minGrade = 1.0,
    this.maxGrade = 5.0,
    required this.levels,
  });

  static PerformanceScale preset(String id) {
    switch (id) {
      case 'latam_10':
        return const PerformanceScale(
          enabled: true,
          presetId: 'latam_10',
          minGrade: 0.0,
          maxGrade: 10.0,
          levels: [
            ScaleLevel(label: 'Excelente', shortLabel: 'Exc.', minScore: 9.0, colorHex: '#0B6B55'),
            ScaleLevel(label: 'Sobresaliente', shortLabel: 'Sob.', minScore: 8.0, colorHex: '#1F4E8C'),
            ScaleLevel(label: 'Aceptable', shortLabel: 'Acep.', minScore: 6.0, colorHex: '#B45309'),
            ScaleLevel(label: 'Insuficiente', shortLabel: 'Ins.', minScore: 0.0, colorHex: '#A12A2A'),
          ],
        );
      case 'pct_100':
        return const PerformanceScale(
          enabled: true,
          presetId: 'pct_100',
          minGrade: 0.0,
          maxGrade: 100.0,
          levels: [
            ScaleLevel(label: 'Excelente', shortLabel: 'Exc.', minScore: 90.0, colorHex: '#0B6B55'),
            ScaleLevel(label: 'Bueno', shortLabel: 'Bueno', minScore: 80.0, colorHex: '#1F4E8C'),
            ScaleLevel(label: 'Aprobado', shortLabel: 'Aprob.', minScore: 60.0, colorHex: '#B45309'),
            ScaleLevel(label: 'Reprobado', shortLabel: 'Repr.', minScore: 0.0, colorHex: '#A12A2A'),
          ],
        );
      case 'letras':
        return const PerformanceScale(
          enabled: true,
          presetId: 'letras',
          minGrade: 1.0,
          maxGrade: 5.0,
          levels: [
            ScaleLevel(label: 'A (Sobresaliente)', shortLabel: 'A', minScore: 4.5, colorHex: '#0B6B55'),
            ScaleLevel(label: 'B (Bueno)', shortLabel: 'B', minScore: 3.8, colorHex: '#1F4E8C'),
            ScaleLevel(label: 'C (Suficiente)', shortLabel: 'C', minScore: 3.0, colorHex: '#B45309'),
            ScaleLevel(label: 'D (Por mejorar)', shortLabel: 'D', minScore: 2.0, colorHex: '#C2410C'),
            ScaleLevel(label: 'F (Insuficiente)', shortLabel: 'F', minScore: 1.0, colorHex: '#A12A2A'),
          ],
        );
      case 'col_siee':
      default:
        return const PerformanceScale(
          enabled: true,
          presetId: 'col_siee',
          minGrade: 1.0,
          maxGrade: 5.0,
          levels: [
            ScaleLevel(label: 'Superior', shortLabel: 'Sup.', minScore: 4.6, colorHex: '#0B6B55'),
            ScaleLevel(label: 'Alto', shortLabel: 'Alto', minScore: 4.0, colorHex: '#1F4E8C'),
            ScaleLevel(label: 'Básico', shortLabel: 'Bás.', minScore: 3.0, colorHex: '#B45309'),
            ScaleLevel(label: 'Bajo', shortLabel: 'Bajo', minScore: 1.0, colorHex: '#A12A2A'),
          ],
        );
    }
  }

  PerformanceScale copyWith({
    bool? enabled,
    String? presetId,
    double? minGrade,
    double? maxGrade,
    List<ScaleLevel>? levels,
  }) =>
      PerformanceScale(
        enabled: enabled ?? this.enabled,
        presetId: presetId ?? this.presetId,
        minGrade: minGrade ?? this.minGrade,
        maxGrade: maxGrade ?? this.maxGrade,
        levels: levels ?? this.levels,
      );

  factory PerformanceScale.fromJson(Map<String, dynamic>? j) {
    if (j == null) return PerformanceScale.preset('col_siee');
    final rawLevels = (j['levels'] is List)
        ? (j['levels'] as List)
            .whereType<Map>()
            .map((e) => ScaleLevel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <ScaleLevel>[];
    final def = PerformanceScale.preset((j['preset'] ?? 'col_siee').toString());
    return PerformanceScale(
      enabled: j['enabled'] != false,
      presetId: (j['preset'] ?? 'col_siee').toString(),
      minGrade: (j['min'] is num) ? (j['min'] as num).toDouble() : def.minGrade,
      maxGrade: (j['max'] is num) ? (j['max'] as num).toDouble() : def.maxGrade,
      levels: rawLevels.isNotEmpty ? rawLevels : def.levels,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'preset': presetId,
        'min': minGrade,
        'max': maxGrade,
        'levels': levels.map((l) => l.toJson()).toList(),
      };
}

class RubricLevel {
  final String id;
  final String label;
  final double points;
  final String desc;

  const RubricLevel({
    required this.id,
    required this.label,
    required this.points,
    this.desc = '',
  });

  RubricLevel copyWith({String? label, double? points, String? desc}) =>
      RubricLevel(
        id: id,
        label: label ?? this.label,
        points: points ?? this.points,
        desc: desc ?? this.desc,
      );

  factory RubricLevel.fromJson(Map<String, dynamic> j) => RubricLevel(
        id: (j['id'] ?? genUid()).toString(),
        label: (j['label'] ?? 'Nivel').toString(),
        points: (j['pts'] is num) ? (j['pts'] as num).toDouble() : 3.0,
        desc: (j['desc'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'pts': points,
        if (desc.isNotEmpty) 'desc': desc,
      };
}

class RubricCriterion {
  final String id;
  final String name;
  final int weight;
  final List<RubricLevel> levels;

  const RubricCriterion({
    required this.id,
    required this.name,
    this.weight = 1,
    required this.levels,
  });

  RubricCriterion copyWith({
    String? name,
    int? weight,
    List<RubricLevel>? levels,
  }) =>
      RubricCriterion(
        id: id,
        name: name ?? this.name,
        weight: weight ?? this.weight,
        levels: levels ?? this.levels,
      );

  factory RubricCriterion.fromJson(Map<String, dynamic> j) => RubricCriterion(
        id: (j['id'] ?? genUid()).toString(),
        name: (j['name'] ?? 'Criterio').toString(),
        weight: (j['w'] is num) ? (j['w'] as num).toInt().clamp(1, 100) : 1,
        levels: (j['levels'] is List)
            ? (j['levels'] as List)
                .whereType<Map>()
                .map((e) => RubricLevel.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'w': weight,
        'levels': levels.map((l) => l.toJson()).toList(),
      };
}

class Rubric {
  final String id;
  final String name;
  final String kind; // rubrica | cotejo
  final List<RubricCriterion> criteria;
  final int created;

  const Rubric({
    required this.id,
    required this.name,
    this.kind = 'rubrica',
    required this.criteria,
    this.created = 0,
  });

  Rubric copyWith({
    String? name,
    String? kind,
    List<RubricCriterion>? criteria,
  }) =>
      Rubric(
        id: id,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        criteria: criteria ?? this.criteria,
        created: created,
      );

  static List<RubricLevel> defaultRubricLevels() => const [
        RubricLevel(id: 'sup', label: 'Superior', points: 5.0, desc: 'Domina el criterio con autonomía y precisión'),
        RubricLevel(id: 'alt', label: 'Alto', points: 4.2, desc: 'Cumple adecuadamente con mínimos ajustes'),
        RubricLevel(id: 'bas', label: 'Básico', points: 3.3, desc: 'Cumple lo esencial con apoyo ocasional'),
        RubricLevel(id: 'baj', label: 'Bajo', points: 2.0, desc: 'Presenta dificultades y requiere refuerzo'),
      ];

  static List<RubricLevel> defaultChecklistLevels() => const [
        RubricLevel(id: 'si', label: 'Logrado', points: 5.0),
        RubricLevel(id: 'pro', label: 'En proceso', points: 3.5),
        RubricLevel(id: 'no', label: 'No logrado', points: 1.5),
      ];

  static Rubric sampleRubric() => Rubric(
        id: genUid(),
        name: 'Rúbrica de exposición / taller',
        kind: 'rubrica',
        created: DateTime.now().millisecondsSinceEpoch,
        criteria: [
          RubricCriterion(
            id: genUid(),
            name: 'Dominio conceptual',
            weight: 40,
            levels: defaultRubricLevels(),
          ),
          RubricCriterion(
            id: genUid(),
            name: 'Procedimiento y claridad',
            weight: 35,
            levels: defaultRubricLevels(),
          ),
          RubricCriterion(
            id: genUid(),
            name: 'Presentación y participación',
            weight: 25,
            levels: defaultRubricLevels(),
          ),
        ],
      );

  static Rubric sampleChecklist() => Rubric(
        id: genUid(),
        name: 'Lista de cotejo de laboratorio',
        kind: 'cotejo',
        created: DateTime.now().millisecondsSinceEpoch,
        criteria: [
          RubricCriterion(
            id: genUid(),
            name: 'Trae materiales y normas de seguridad',
            weight: 25,
            levels: defaultChecklistLevels(),
          ),
          RubricCriterion(
            id: genUid(),
            name: 'Sigue el procedimiento experimental',
            weight: 35,
            levels: defaultChecklistLevels(),
          ),
          RubricCriterion(
            id: genUid(),
            name: 'Registra observaciones y conclusiones',
            weight: 25,
            levels: defaultChecklistLevels(),
          ),
          RubricCriterion(
            id: genUid(),
            name: 'Deja la mesa limpia y ordenada',
            weight: 15,
            levels: defaultChecklistLevels(),
          ),
        ],
      );

  factory Rubric.fromJson(Map<String, dynamic> j) => Rubric(
        id: (j['id'] ?? genUid()).toString(),
        name: (j['name'] ?? 'Rúbrica').toString(),
        kind: (j['kind'] == 'cotejo') ? 'cotejo' : 'rubrica',
        criteria: (j['criteria'] is List)
            ? (j['criteria'] as List)
                .whereType<Map>()
                .map((e) =>
                    RubricCriterion.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : [],
        created: (j['created'] is num) ? (j['created'] as num).toInt() : 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'criteria': criteria.map((c) => c.toJson()).toList(),
        'created': created,
      };
}

class RubricEval {
  final String rubricId;
  final Map<String, String> selections; // criterionId -> levelId
  final String note;
  final double score;
  final int ts;

  const RubricEval({
    required this.rubricId,
    required this.selections,
    this.note = '',
    required this.score,
    this.ts = 0,
  });

  factory RubricEval.fromJson(Map<String, dynamic> j) {
    final sel = <String, String>{};
    if (j['sel'] is Map) {
      (j['sel'] as Map).forEach((k, v) {
        if (v != null) sel[k.toString()] = v.toString();
      });
    }
    return RubricEval(
      rubricId: (j['rid'] ?? '').toString(),
      selections: sel,
      note: (j['note'] ?? '').toString(),
      score: (j['score'] is num) ? (j['score'] as num).toDouble() : 0.0,
      ts: (j['ts'] is num) ? (j['ts'] as num).toInt() : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'rid': rubricId,
        'sel': selections,
        if (note.isNotEmpty) 'note': note,
        'score': score,
        'ts': ts,
      };
}

class GradeMod {
  final String kind; // 'niv' (nivelación) | 'cor' (corrección)
  final double? prev;
  final double raw;
  final String rule; // 'replace' | 'avg' | 'cap'
  final String date;
  final String note;

  const GradeMod({
    required this.kind,
    this.prev,
    required this.raw,
    this.rule = 'replace',
    this.date = '',
    this.note = '',
  });

  factory GradeMod.fromJson(Map<String, dynamic> j) => GradeMod(
        kind: (j['k'] == 'niv') ? 'niv' : 'cor',
        prev: (j['p'] is num) ? (j['p'] as num).toDouble() : null,
        raw: (j['r'] is num) ? (j['r'] as num).toDouble() : 0.0,
        rule: (j['ru'] ?? 'replace').toString(),
        date: (j['d'] ?? '').toString(),
        note: (j['n'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'k': kind,
        if (prev != null) 'p': prev,
        'r': raw,
        if (kind == 'niv') 'ru': rule,
        if (date.isNotEmpty) 'd': date,
        if (note.isNotEmpty) 'n': note,
      };
}

class Exemption {
  final String reason; // med, just, tarde, otro
  final String note;
  final String date;

  const Exemption({
    required this.reason,
    this.note = '',
    this.date = '',
  });

  factory Exemption.fromJson(Map<String, dynamic> j) => Exemption(
        reason: (j['r'] ?? 'otro').toString(),
        note: (j['n'] ?? '').toString(),
        date: (j['d'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'r': reason, 'n': note, 'd': date};
}

class Recovery {
  final String id;
  final String studentId;
  final int period;
  final String type; // Nivelación, Validación, Recuperación
  final double prev;
  final double nueva;
  final String rule; // replace, avg, cap
  final String obs;
  final String date;

  const Recovery({
    required this.id,
    required this.studentId,
    required this.period,
    required this.type,
    required this.prev,
    required this.nueva,
    required this.rule,
    this.obs = '',
    required this.date,
  });

  factory Recovery.fromJson(Map<String, dynamic> j) => Recovery(
        id: (j['id'] ?? genUid()).toString(),
        studentId: (j['sid'] ?? '').toString(),
        period: (j['period'] is num) ? (j['period'] as num).toInt() : 1,
        type: (j['type'] ?? 'Recuperación').toString(),
        prev: (j['prev'] is num) ? (j['prev'] as num).toDouble() : 1.0,
        nueva: (j['nueva'] is num) ? (j['nueva'] as num).toDouble() : 3.0,
        rule: (j['rule'] ?? 'cap').toString(),
        obs: (j['obs'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'sid': studentId,
        'period': period,
        'type': type,
        'prev': prev,
        'nueva': nueva,
        'rule': rule,
        'obs': obs,
        'date': date,
      };
}

class AttendanceEntry {
  final String? status; // P, A, R, E
  final String? excuse;
  final bool uniform;
  final String uniformNote;

  const AttendanceEntry({
    this.status,
    this.excuse,
    this.uniform = false,
    this.uniformNote = '',
  });

  AttendanceEntry copyWith({
    String? status,
    bool clearStatus = false,
    String? excuse,
    bool clearExcuse = false,
    bool? uniform,
    String? uniformNote,
  }) =>
      AttendanceEntry(
        status: clearStatus ? null : (status ?? this.status),
        excuse: clearExcuse ? null : (excuse ?? this.excuse),
        uniform: uniform ?? this.uniform,
        uniformNote: uniformNote ?? this.uniformNote,
      );

  factory AttendanceEntry.fromJson(Map<String, dynamic> j) => AttendanceEntry(
        status: j['s']?.toString(),
        excuse: j['j']?.toString(),
        uniform: j['uni'] == true,
        uniformNote: (j['un'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        's': status,
        'j': excuse,
        'uni': uniform,
        'un': uniformNote,
      };
}

class Observation {
  final String id;
  final String courseId;
  final String studentId;
  final String date;
  final int ts;
  final String type; // pos, neg, neu
  final String cat;
  final String note;
  final String commitment;
  final bool ack;
  final String by;

  const Observation({
    required this.id,
    required this.courseId,
    required this.studentId,
    required this.date,
    required this.ts,
    required this.type,
    required this.cat,
    this.note = '',
    this.commitment = '',
    this.ack = false,
    this.by = '',
  });

  Observation copyWith({
    String? type,
    String? cat,
    String? date,
    String? note,
    String? commitment,
    bool? ack,
  }) =>
      Observation(
        id: id,
        courseId: courseId,
        studentId: studentId,
        date: date ?? this.date,
        ts: ts,
        type: type ?? this.type,
        cat: cat ?? this.cat,
        note: note ?? this.note,
        commitment: commitment ?? this.commitment,
        ack: ack ?? this.ack,
        by: by,
      );

  factory Observation.fromJson(Map<String, dynamic> j) => Observation(
        id: (j['id'] ?? genUid()).toString(),
        courseId: (j['cid'] ?? '').toString(),
        studentId: (j['sid'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
        ts: (j['ts'] is num) ? (j['ts'] as num).toInt() : 0,
        type: (j['type'] ?? 'neu').toString(),
        cat: (j['cat'] ?? 'otro').toString(),
        note: (j['note'] ?? '').toString(),
        commitment: (j['act'] ?? '').toString(),
        ack: j['ack'] == true,
        by: (j['by'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'cid': courseId,
        'sid': studentId,
        'date': date,
        'ts': ts,
        'type': type,
        'cat': cat,
        'note': note,
        'act': commitment,
        'ack': ack,
        'by': by,
      };
}

class CourseGroups {
  final int ts;
  final String mode; // size, count, lab
  final String strat; // rand, bal, near, lab
  final List<List<String>> teams;

  const CourseGroups({
    required this.ts,
    this.mode = 'size',
    this.strat = 'rand',
    required this.teams,
  });

  factory CourseGroups.fromJson(Map<String, dynamic> j) {
    final rawTeams = (j['teams'] is List) ? (j['teams'] as List) : const [];
    return CourseGroups(
      ts: (j['ts'] is num) ? (j['ts'] as num).toInt() : 0,
      mode: (j['mode'] ?? 'size').toString(),
      strat: (j['strat'] ?? 'rand').toString(),
      teams: rawTeams
          .whereType<List>()
          .map((t) => t.map((e) => e.toString()).toList())
          .where((t) => t.isNotEmpty)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'ts': ts,
        'mode': mode,
        'strat': strat,
        'teams': teams,
      };
}

class LabConfig {
  static const int stride = 8;

  final String id;
  String name;
  int mesas;
  int puestos;
  List<int> sillas;

  LabConfig({
    required this.id,
    required this.name,
    required this.mesas,
    required this.puestos,
    List<int>? sillas,
  }) : sillas = List<int>.from(sillas ?? List.filled(mesas, puestos)) {
    fix();
  }

  void fix() {
    mesas = mesas.clamp(1, 30);
    puestos = puestos.clamp(1, stride);
    while (sillas.length < mesas) {
      sillas.add(puestos);
    }
    if (sillas.length > mesas) {
      sillas = sillas.sublist(0, mesas);
    }
    for (var i = 0; i < sillas.length; i++) {
      sillas[i] = sillas[i].clamp(1, stride);
    }
  }

  int get totalCapacity => sillas.fold(0, (a, b) => a + b);

  factory LabConfig.fromJson(Map<String, dynamic> j) {
    final m = (j['mesas'] is num) ? (j['mesas'] as num).toInt() : 8;
    final p = (j['puestos'] is num) ? (j['puestos'] as num).toInt() : 6;
    final rawS = (j['sillas'] is List)
        ? (j['sillas'] as List)
            .whereType<num>()
            .map((e) => e.toInt())
            .toList()
        : null;
    return LabConfig(
      id: (j['id'] ?? genUid()).toString(),
      name: (j['name'] ?? 'Laboratorio').toString(),
      mesas: m,
      puestos: p,
      sillas: rawS,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mesas': mesas,
        'puestos': puestos,
        'sillas': sillas,
      };
}

class ScheduleBlock {
  final String id;
  final int day; // 1=Lun .. 6=Sáb
  final String start; // HH:mm
  final String end; // HH:mm
  final String courseId;
  final String subject;
  final String room;

  const ScheduleBlock({
    required this.id,
    required this.day,
    required this.start,
    required this.end,
    required this.courseId,
    this.subject = '',
    this.room = '',
  });

  ScheduleBlock copyWith({
    int? day,
    String? start,
    String? end,
    String? courseId,
    String? subject,
    String? room,
  }) =>
      ScheduleBlock(
        id: id,
        day: day ?? this.day,
        start: start ?? this.start,
        end: end ?? this.end,
        courseId: courseId ?? this.courseId,
        subject: subject ?? this.subject,
        room: room ?? this.room,
      );

  factory ScheduleBlock.fromJson(Map<String, dynamic> j) => ScheduleBlock(
        id: (j['id'] ?? genUid()).toString(),
        day: (j['day'] is num) ? (j['day'] as num).toInt().clamp(1, 6) : 1,
        start: (j['s'] ?? '07:00').toString(),
        end: (j['e'] ?? '07:55').toString(),
        courseId: (j['cid'] ?? '').toString(),
        subject: (j['subj'] ?? '').toString(),
        room: (j['room'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'day': day,
        's': start,
        'e': end,
        'cid': courseId,
        'subj': subject,
        'room': room,
      };
}

class PlanItem {
  final String id;
  final String courseId;
  final String title;
  final String kind; // clase, actividad, evaluacion, tarea, otro
  final String date;
  final String desc;
  final String link;
  final bool done;
  final String actId;
  final int created;

  const PlanItem({
    required this.id,
    required this.courseId,
    required this.title,
    this.kind = 'clase',
    this.date = '',
    this.desc = '',
    this.link = '',
    this.done = false,
    this.actId = '',
    this.created = 0,
  });

  PlanItem copyWith({
    String? courseId,
    String? title,
    String? kind,
    String? date,
    String? desc,
    String? link,
    bool? done,
    String? actId,
  }) =>
      PlanItem(
        id: id,
        courseId: courseId ?? this.courseId,
        title: title ?? this.title,
        kind: kind ?? this.kind,
        date: date ?? this.date,
        desc: desc ?? this.desc,
        link: link ?? this.link,
        done: done ?? this.done,
        actId: actId ?? this.actId,
        created: created,
      );

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
        id: (j['id'] ?? genUid()).toString(),
        courseId: (j['cid'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        kind: (j['kind'] ?? 'actividad').toString(),
        date: (j['date'] ?? '').toString(),
        desc: (j['desc'] ?? '').toString(),
        link: (j['link'] ?? '').toString(),
        done: j['done'] == true,
        actId: (j['act'] ?? '').toString(),
        created: (j['created'] is num) ? (j['created'] as num).toInt() : 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'cid': courseId,
        'title': title,
        'kind': kind,
        'date': date,
        'desc': desc,
        'link': link,
        'done': done,
        if (actId.isNotEmpty) 'act': actId,
        'created': created,
      };
}

class PendingNotice {
  final String id;
  final String key;
  final String event; // ret, aus, eva, uni, nota, tarea, obs
  final String studentId;
  final String courseId;
  final int ts;
  final String date;
  final String activityId;
  final String obsId;
  final bool sent;

  const PendingNotice({
    required this.id,
    required this.key,
    required this.event,
    required this.studentId,
    required this.courseId,
    required this.ts,
    this.date = '',
    this.activityId = '',
    this.obsId = '',
    this.sent = false,
  });

  PendingNotice copyWith({bool? sent}) => PendingNotice(
        id: id,
        key: key,
        event: event,
        studentId: studentId,
        courseId: courseId,
        ts: ts,
        date: date,
        activityId: activityId,
        obsId: obsId,
        sent: sent ?? this.sent,
      );

  factory PendingNotice.fromJson(Map<String, dynamic> j) {
    final ex = (j['ex'] is Map) ? Map<String, dynamic>.from(j['ex'] as Map) : const <String, dynamic>{};
    return PendingNotice(
      id: (j['id'] ?? genUid()).toString(),
      key: (j['key'] ?? '').toString(),
      event: (j['ev'] ?? 'aus').toString(),
      studentId: (j['sid'] ?? '').toString(),
      courseId: (j['cid'] ?? '').toString(),
      ts: (j['ts'] is num) ? (j['ts'] as num).toInt() : 0,
      date: (ex['date'] ?? '').toString(),
      activityId: (ex['aid'] ?? '').toString(),
      obsId: (ex['oid'] ?? '').toString(),
      sent: j['sent'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'key': key,
        'ev': event,
        'sid': studentId,
        'cid': courseId,
        'ts': ts,
        'ex': {
          if (date.isNotEmpty) 'date': date,
          if (activityId.isNotEmpty) 'aid': activityId,
          if (obsId.isNotEmpty) 'oid': obsId,
        },
        'sent': sent,
      };
}

class YearData {
  List<Course> courses;
  List<Student> students;
  Map<String, List<GradeCategory>> categories;
  List<Activity> activities;
  Map<String, double> grades; // aid|sid -> note
  Map<String, bool> missing; // aid|sid -> true
  Map<String, int> absent; // aid|sid -> 1|0
  Map<String, Exemption> exempt; // aid|sid -> Exemption
  List<Recovery> recoveries;
  Map<String, Map<String, Map<String, AttendanceEntry>>> att; // cid -> date -> sid
  Map<String, List<String?>> layouts; // cid|salon or cid|lab2|labId -> [sid|null]
  Map<String, CourseGroups> groups; // cid -> CourseGroups
  List<Observation> obs;
  List<ScheduleBlock> sched;
  List<PlanItem> plan;
  List<PendingNotice> avisos;
  Map<String, RubricEval> rubricEvals; // aid|sid -> RubricEval
  Map<String, GradeMod> gradeMods; // aid|sid -> GradeMod (niv/cor)
  Map<String, String> gradeNotes; // aid|sid -> comentario de la nota
  Map<String, String> periodComments; // cid|period|sid -> comentario general del periodo
  Map<String, int> activityCounts; // aid|sid -> conteo de entregas/sellos
  List<ClassJournalEntry> journal; // diario de clase
  List<HolidayEntry> holidays; // días festivos / inhábiles

  YearData({
    List<Course>? courses,
    List<Student>? students,
    Map<String, List<GradeCategory>>? categories,
    List<Activity>? activities,
    Map<String, double>? grades,
    Map<String, bool>? missing,
    Map<String, int>? absent,
    Map<String, Exemption>? exempt,
    List<Recovery>? recoveries,
    Map<String, Map<String, Map<String, AttendanceEntry>>>? att,
    Map<String, List<String?>>? layouts,
    Map<String, CourseGroups>? groups,
    List<Observation>? obs,
    List<ScheduleBlock>? sched,
    List<PlanItem>? plan,
    List<PendingNotice>? avisos,
    Map<String, RubricEval>? rubricEvals,
    Map<String, GradeMod>? gradeMods,
    Map<String, String>? gradeNotes,
    Map<String, String>? periodComments,
    Map<String, int>? activityCounts,
    List<ClassJournalEntry>? journal,
    List<HolidayEntry>? holidays,
  })  : courses = courses ?? [],
        students = students ?? [],
        categories = categories ?? {},
        activities = activities ?? [],
        grades = grades ?? {},
        missing = missing ?? {},
        absent = absent ?? {},
        exempt = exempt ?? {},
        recoveries = recoveries ?? [],
        att = att ?? {},
        layouts = layouts ?? {},
        groups = groups ?? {},
        obs = obs ?? [],
        sched = sched ?? [],
        plan = plan ?? [],
        avisos = avisos ?? [],
        rubricEvals = rubricEvals ?? {},
        gradeMods = gradeMods ?? {},
        gradeNotes = gradeNotes ?? {},
        periodComments = periodComments ?? {},
        activityCounts = activityCounts ?? {},
        journal = journal ?? [],
        holidays = holidays ?? [];

  factory YearData.fromJson(Map<String, dynamic> j) {
    final cats = <String, List<GradeCategory>>{};
    if (j['categories'] is Map) {
      (j['categories'] as Map).forEach((k, v) {
        if (v is List) {
          cats[k.toString()] = v
              .whereType<Map>()
              .map((e) => GradeCategory.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      });
    }

    final grades = <String, double>{};
    if (j['grades'] is Map) {
      (j['grades'] as Map).forEach((k, v) {
        if (v is num) grades[k.toString()] = v.toDouble();
      });
    }

    final missing = <String, bool>{};
    if (j['missing'] is Map) {
      (j['missing'] as Map).forEach((k, v) {
        if (v == true || v == 1) missing[k.toString()] = true;
      });
    }

    final absent = <String, int>{};
    if (j['absent'] is Map) {
      (j['absent'] as Map).forEach((k, v) {
        if (v is num) absent[k.toString()] = v.toInt();
      });
    }

    final exempt = <String, Exemption>{};
    if (j['exempt'] is Map) {
      (j['exempt'] as Map).forEach((k, v) {
        if (v is Map) {
          exempt[k.toString()] =
              Exemption.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }

    final att = <String, Map<String, Map<String, AttendanceEntry>>>{};
    if (j['att'] is Map) {
      (j['att'] as Map).forEach((cid, dates) {
        if (dates is Map) {
          final byDate = <String, Map<String, AttendanceEntry>>{};
          dates.forEach((dt, stuMap) {
            if (stuMap is Map) {
              final byStu = <String, AttendanceEntry>{};
              stuMap.forEach((sid, entry) {
                if (entry is Map) {
                  byStu[sid.toString()] =
                      AttendanceEntry.fromJson(Map<String, dynamic>.from(entry));
                }
              });
              byDate[dt.toString()] = byStu;
            }
          });
          att[cid.toString()] = byDate;
        }
      });
    }

    final layouts = <String, List<String?>>{};
    if (j['layouts'] is Map) {
      (j['layouts'] as Map).forEach((k, v) {
        if (v is List) {
          layouts[k.toString()] =
              v.map((e) => e == null ? null : e.toString()).toList();
        }
      });
    }

    final groups = <String, CourseGroups>{};
    if (j['groups'] is Map) {
      (j['groups'] as Map).forEach((k, v) {
        if (v is Map) {
          groups[k.toString()] =
              CourseGroups.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }

    final rubricEvals = <String, RubricEval>{};
    if (j['rubricEvals'] is Map) {
      (j['rubricEvals'] as Map).forEach((k, v) {
        if (v is Map) {
          rubricEvals[k.toString()] =
              RubricEval.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }

    final gradeMods = <String, GradeMod>{};
    if (j['gradeMods'] is Map) {
      (j['gradeMods'] as Map).forEach((k, v) {
        if (v is Map) {
          gradeMods[k.toString()] =
              GradeMod.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }

    final gradeNotes = <String, String>{};
    if (j['gradeNotes'] is Map) {
      (j['gradeNotes'] as Map).forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty) {
          gradeNotes[k.toString()] = v.toString();
        }
      });
    }

    final periodComments = <String, String>{};
    if (j['periodComments'] is Map) {
      (j['periodComments'] as Map).forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty) {
          periodComments[k.toString()] = v.toString();
        }
      });
    }

    final activityCounts = <String, int>{};
    if (j['activityCounts'] is Map) {
      (j['activityCounts'] as Map).forEach((k, v) {
        if (v is num) activityCounts[k.toString()] = v.toInt();
      });
    }

    return YearData(
      courses: (j['courses'] is List)
          ? (j['courses'] as List)
              .whereType<Map>()
              .map((e) => Course.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      students: (j['students'] is List)
          ? (j['students'] as List)
              .whereType<Map>()
              .map((e) => Student.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      categories: cats,
      activities: (j['activities'] is List)
          ? (j['activities'] as List)
              .whereType<Map>()
              .map((e) => Activity.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      grades: grades,
      missing: missing,
      absent: absent,
      exempt: exempt,
      recoveries: (j['recoveries'] is List)
          ? (j['recoveries'] as List)
              .whereType<Map>()
              .map((e) => Recovery.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      att: att,
      layouts: layouts,
      groups: groups,
      obs: (j['obs'] is List)
          ? (j['obs'] as List)
              .whereType<Map>()
              .map((e) => Observation.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      sched: (j['sched'] is List)
          ? (j['sched'] as List)
              .whereType<Map>()
              .map((e) => ScheduleBlock.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      plan: (j['plan'] is List)
          ? (j['plan'] as List)
              .whereType<Map>()
              .map((e) => PlanItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      avisos: (j['avisos'] is List)
          ? (j['avisos'] as List)
              .whereType<Map>()
              .map((e) => PendingNotice.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      rubricEvals: rubricEvals,
      gradeMods: gradeMods,
      gradeNotes: gradeNotes,
      periodComments: periodComments,
      activityCounts: activityCounts,
      journal: (j['journal'] is List)
          ? (j['journal'] as List)
              .whereType<Map>()
              .map((e) =>
                  ClassJournalEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
      holidays: (j['holidays'] is List)
          ? (j['holidays'] as List)
              .whereType<Map>()
              .map((e) => HolidayEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'courses': courses.map((c) => c.toJson()).toList(),
        'students': students.map((s) => s.toJson()).toList(),
        'categories': categories
            .map((k, v) => MapEntry(k, v.map((c) => c.toJson()).toList())),
        'activities': activities.map((a) => a.toJson()).toList(),
        'grades': grades,
        'missing': missing.map((k, v) => MapEntry(k, v ? 1 : 0)),
        'absent': absent,
        'exempt': exempt.map((k, v) => MapEntry(k, v.toJson())),
        'recoveries': recoveries.map((r) => r.toJson()).toList(),
        'att': att.map((cid, dates) => MapEntry(
              cid,
              dates.map((dt, stus) => MapEntry(
                    dt,
                    stus.map((sid, e) => MapEntry(sid, e.toJson())),
                  )),
            )),
        'layouts': layouts,
        'groups': groups.map((k, v) => MapEntry(k, v.toJson())),
        'obs': obs.map((o) => o.toJson()).toList(),
        'sched': sched.map((b) => b.toJson()).toList(),
        'plan': plan.map((q) => q.toJson()).toList(),
        'avisos': avisos.map((a) => a.toJson()).toList(),
        if (rubricEvals.isNotEmpty)
          'rubricEvals': rubricEvals.map((k, v) => MapEntry(k, v.toJson())),
        if (gradeMods.isNotEmpty)
          'gradeMods': gradeMods.map((k, v) => MapEntry(k, v.toJson())),
        if (gradeNotes.isNotEmpty) 'gradeNotes': gradeNotes,
        if (periodComments.isNotEmpty) 'periodComments': periodComments,
        if (activityCounts.isNotEmpty) 'activityCounts': activityCounts,
        if (journal.isNotEmpty)
          'journal': journal.map((e) => e.toJson()).toList(),
        if (holidays.isNotEmpty)
          'holidays': holidays.map((h) => h.toJson()).toList(),
      };
}

class AppSettings {
  String docente;
  String asignatura;
  String institucion;
  int period;
  int nper;
  double pass;
  double absMin;
  int umbral;
  String pais;
  int salonCols;
  String orden; // nombre | apellido
  int nap; // 1 | 2
  String fmtn; // na | an
  List<String> pstart;
  String pdfObs;
  Map<String, bool> avisosCfg;
  String themeId; // moderno, tinta, sepia, claro, oscuro, contraste, matrix, bladerunner, ambar, synthwave
  String accentKey; // indigo, verde, azul, coral, morado, ambar, cian, grafito
  double textScale; // 0.9 .. 1.2
  int keepSnaps;
  PerformanceScale scale;
  bool autoSyncDrive;
  bool classReminders;
  int reminderMinutes;
  bool weeklyBackupReminder;
  bool showCriteriaRow;
  bool showAvatarsInGrid;

  AppSettings({
    this.docente = '',
    this.asignatura = '',
    this.institucion = '',
    this.period = 4,
    this.nper = 4,
    this.pass = 3.0,
    this.absMin = 1.0,
    this.umbral = 3,
    this.pais = '57',
    this.salonCols = 4,
    this.orden = 'nombre',
    this.nap = 2,
    this.fmtn = 'na',
    List<String>? pstart,
    this.pdfObs = '',
    Map<String, bool>? avisosCfg,
    this.themeId = 'moderno',
    this.accentKey = 'indigo',
    this.textScale = 1.0,
    this.keepSnaps = 10,
    PerformanceScale? scale,
    this.autoSyncDrive = true,
    this.classReminders = false,
    this.reminderMinutes = 10,
    this.weeklyBackupReminder = false,
    this.showCriteriaRow = true,
    this.showAvatarsInGrid = true,
  })  : pstart = pstart ?? ['01-15', '04-06', '07-06', '09-28'],
        scale = scale ?? PerformanceScale.preset('col_siee'),
        avisosCfg = avisosCfg ??
            {
              'ret': true,
              'aus': true,
              'eva': true,
              'uni': true,
              'nota': true,
              'tarea': true,
              'obs': true,
            };

  factory AppSettings.fromJson(Map<String, dynamic>? j) {
    if (j == null) return AppSettings();
    String th = 'moderno';
    String acc = 'indigo';
    double scale = 1.0;
    if (j['tema'] is Map) {
      final tMap = j['tema'] as Map;
      if (tMap['id'] != null) {
        final legacy = tMap['id'].toString();
        th = legacy == 'alto' ? 'contraste' : legacy;
      }
      if (tMap['acc'] != null) acc = tMap['acc'].toString();
      if (tMap['size'] is num) {
        scale = ((tMap['size'] as num).toDouble() / 100.0).clamp(0.85, 1.25);
      }
    } else if (j['themeId'] != null) {
      th = j['themeId'].toString();
      if (j['accentKey'] != null) acc = j['accentKey'].toString();
      if (j['textScale'] is num) {
        scale = (j['textScale'] as num).toDouble().clamp(0.85, 1.25);
      }
    }
    final rawPstart = (j['pstart'] is List)
        ? (j['pstart'] as List).map((e) => e.toString()).toList()
        : null;
    final rawAv = <String, bool>{
      'ret': true,
      'aus': true,
      'eva': true,
      'uni': true,
      'nota': true,
      'tarea': true,
      'obs': true,
    };
    if (j['avisos'] is Map) {
      (j['avisos'] as Map).forEach((k, v) {
        rawAv[k.toString()] = v == true;
      });
    }
    return AppSettings(
      docente: (j['docente'] ?? '').toString(),
      asignatura: (j['asignatura'] ?? '').toString(),
      institucion: (j['institucion'] ?? '').toString(),
      period: (j['period'] is num) ? (j['period'] as num).toInt().clamp(1, 6) : 4,
      nper: (j['nper'] is num) ? (j['nper'] as num).toInt().clamp(1, 6) : 4,
      pass: (j['pass'] is num) ? (j['pass'] as num).toDouble() : 3.0,
      absMin: (j['absMin'] is num) ? (j['absMin'] as num).toDouble() : 1.0,
      umbral: (j['umbral'] is num) ? (j['umbral'] as num).toInt().clamp(1, 50) : 3,
      pais: (j['pais'] ?? '57').toString(),
      salonCols:
          (j['salonCols'] is num) ? (j['salonCols'] as num).toInt().clamp(2, 8) : 4,
      orden: (j['orden'] == 'apellido') ? 'apellido' : 'nombre',
      nap: (j['nap'] is num && (j['nap'] as num).toInt() == 1) ? 1 : 2,
      fmtn: (j['fmtn'] == 'an') ? 'an' : 'na',
      pstart: (rawPstart != null && rawPstart.isNotEmpty) ? rawPstart : null,
      pdfObs: (j['pdfObs'] ?? '').toString(),
      avisosCfg: rawAv,
      themeId: th,
      accentKey: acc,
      textScale: scale,
      keepSnaps: (j['keep'] is num) ? (j['keep'] as num).toInt().clamp(1, 30) : 10,
      scale: PerformanceScale.fromJson(
        j['scale'] is Map ? Map<String, dynamic>.from(j['scale'] as Map) : null,
      ),
      autoSyncDrive: j['autoSyncDrive'] != false,
      classReminders: j['classReminders'] == true,
      reminderMinutes: (j['reminderMinutes'] is num)
          ? (j['reminderMinutes'] as num).toInt().clamp(5, 60)
          : 10,
      weeklyBackupReminder: j['weeklyBackupReminder'] == true,
      showCriteriaRow: j['showCriteriaRow'] != false,
      showAvatarsInGrid: j['showAvatarsInGrid'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'docente': docente,
        'asignatura': asignatura,
        'institucion': institucion,
        'period': period,
        'nper': nper,
        'pass': pass,
        'absMin': absMin,
        'umbral': umbral,
        'pais': pais,
        'salonCols': salonCols,
        'orden': orden,
        'nap': nap,
        'fmtn': fmtn,
        'pstart': pstart,
        'pdfObs': pdfObs,
        'avisos': avisosCfg,
        'keep': keepSnaps,
        'scale': scale.toJson(),
        'autoSyncDrive': autoSyncDrive,
        'classReminders': classReminders,
        'reminderMinutes': reminderMinutes,
        'weeklyBackupReminder': weeklyBackupReminder,
        'showCriteriaRow': showCriteriaRow,
        'showAvatarsInGrid': showAvatarsInGrid,
        'themeId': themeId,
        'accentKey': accentKey,
        'textScale': textScale,
        'tema': {
          'id': themeId,
          'acc': accentKey,
          'size': (textScale * 100).round(),
        },
      };
}

class UserProfile {
  final String id;
  final String name;
  final String pinHash;
  final String salt;
  final int created;

  const UserProfile({
    required this.id,
    required this.name,
    this.pinHash = '',
    this.salt = '',
    this.created = 0,
  });

  bool get hasPin => pinHash.isNotEmpty;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final ini = parts.take(2).map((w) => w[0].toUpperCase()).join();
    return ini.isEmpty ? 'D' : ini;
  }

  UserProfile copyWith({String? name, String? pinHash, String? salt}) =>
      UserProfile(
        id: id,
        name: name ?? this.name,
        pinHash: pinHash ?? this.pinHash,
        salt: salt ?? this.salt,
        created: created,
      );

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: (j['id'] ?? 'main').toString(),
        name: (j['name'] ?? 'Usuario principal').toString(),
        pinHash: (j['pin'] ?? '').toString(),
        salt: (j['salt'] ?? '').toString(),
        created: (j['created'] is num) ? (j['created'] as num).toInt() : 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (pinHash.isNotEmpty) 'pin': pinHash,
        if (salt.isNotEmpty) 'salt': salt,
        'created': created,
      };
}

class LocalSnapshot {
  final String id;
  final int ts;
  final String label;
  final String json;

  const LocalSnapshot({
    required this.id,
    required this.ts,
    required this.label,
    required this.json,
  });

  int get size => json.length;

  factory LocalSnapshot.fromJson(Map<String, dynamic> j) => LocalSnapshot(
        id: (j['id'] ?? genUid()).toString(),
        ts: (j['ts'] is num) ? (j['ts'] as num).toInt() : 0,
        label: (j['label'] ?? 'Copia').toString(),
        json: (j['json'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ts': ts,
        'label': label,
        'json': json,
      };
}

class AppState {
  int v;
  String year;
  Map<String, YearData> years;
  List<LabConfig> labs;
  Map<String, String> templates;
  List<Rubric> rubrics;
  List<EvalCriterion> criteria;
  AppSettings settings;

  AppState({
    this.v = 2,
    required this.year,
    required this.years,
    List<LabConfig>? labs,
    Map<String, String>? templates,
    List<Rubric>? rubrics,
    List<EvalCriterion>? criteria,
    required this.settings,
  })  : labs = labs ?? defaultLabs(),
        templates = templates ?? {},
        rubrics = rubrics ?? [],
        criteria = criteria ?? [];

  static List<LabConfig> defaultLabs() => [
        LabConfig(id: 'labA', name: 'Laboratorio A', mesas: 10, puestos: 6),
        LabConfig(id: 'labB', name: 'Laboratorio B', mesas: 9, puestos: 6),
      ];

  YearData get currentYear => years[year] ??= YearData();

  factory AppState.empty() {
    final y = DateTime.now().year.toString();
    return AppState(
      year: y,
      years: {y: YearData()},
      labs: defaultLabs(),
      settings: AppSettings(),
    );
  }

  /// Importa tanto copias modernas (v2 con `years`) como copias legacy (v1).
  factory AppState.fromBackupJson(Map<String, dynamic> raw) {
    final root = (raw['data'] is Map)
        ? Map<String, dynamic>.from(raw['data'] as Map)
        : raw;
    final settings = AppSettings.fromJson(
      root['settings'] is Map
          ? Map<String, dynamic>.from(root['settings'] as Map)
          : null,
    );
    final years = <String, YearData>{};
    if (root['years'] is Map && (root['years'] as Map).isNotEmpty) {
      (root['years'] as Map).forEach((k, v) {
        if (v is Map) {
          years[k.toString()] =
              YearData.fromJson(Map<String, dynamic>.from(v));
        }
      });
    } else {
      final y = DateTime.now().year.toString();
      years[y] = YearData.fromJson(root);
    }
    var activeYear = (root['year'] ?? '').toString();
    if (!years.containsKey(activeYear)) {
      final sorted = years.keys.toList()..sort();
      activeYear = sorted.last;
    }
    final labs = (root['labs'] is List && (root['labs'] as List).isNotEmpty)
        ? (root['labs'] as List)
            .whereType<Map>()
            .map((e) => LabConfig.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : defaultLabs();
    final templates = <String, String>{};
    if (root['templates'] is Map) {
      (root['templates'] as Map).forEach((k, v) {
        if (v != null) templates[k.toString()] = v.toString();
      });
    }
    final rubrics = (root['rubrics'] is List)
        ? (root['rubrics'] as List)
            .whereType<Map>()
            .map((e) => Rubric.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <Rubric>[];
    final criteria = (root['criteria'] is List)
        ? (root['criteria'] as List)
            .whereType<Map>()
            .map((e) => EvalCriterion.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <EvalCriterion>[];
    return AppState(
      v: 2,
      year: activeYear,
      years: years,
      labs: labs,
      templates: templates,
      rubrics: rubrics,
      criteria: criteria,
      settings: settings,
    );
  }

  Map<String, dynamic> toJson() => {
        'v': v,
        'year': year,
        'years': years.map((k, v) => MapEntry(k, v.toJson())),
        'labs': labs.map((l) => l.toJson()).toList(),
        'templates': templates,
        if (rubrics.isNotEmpty)
          'rubrics': rubrics.map((r) => r.toJson()).toList(),
        if (criteria.isNotEmpty)
          'criteria': criteria.map((c) => c.toJson()).toList(),
        'settings': settings.toJson(),
      };
}
