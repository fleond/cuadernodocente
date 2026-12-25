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
  });

  String get shortName {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length > 1 && parts.last.isNotEmpty) {
      return '${parts.first} ${parts.last[0]}.';
    }
    return parts.isNotEmpty ? parts.first : name;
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

  const Activity({
    required this.id,
    required this.courseId,
    required this.catId,
    required this.period,
    required this.name,
    required this.date,
  });

  Activity copyWith({String? name, String? date, String? catId, int? period}) =>
      Activity(
        id: id,
        courseId: courseId,
        catId: catId ?? this.catId,
        period: period ?? this.period,
        name: name ?? this.name,
        date: date ?? this.date,
      );

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: (j['id'] ?? genUid()).toString(),
        courseId: (j['courseId'] ?? '').toString(),
        catId: (j['catId'] ?? '').toString(),
        period: (j['period'] is num) ? (j['period'] as num).toInt() : 1,
        name: (j['name'] ?? 'Actividad').toString(),
        date: (j['date'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseId': courseId,
        'catId': catId,
        'period': period,
        'name': name,
        'date': date,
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
        obs = obs ?? [];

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
  int salonCols;
  String orden; // nombre | apellido
  int nap; // 1 | 2
  String fmtn; // na | an
  List<String> pstart;
  String themeId; // claro, oscuro, sepia, contraste

  AppSettings({
    this.docente = '',
    this.asignatura = '',
    this.institucion = '',
    this.period = 4,
    this.nper = 4,
    this.pass = 3.0,
    this.absMin = 1.0,
    this.salonCols = 4,
    this.orden = 'nombre',
    this.nap = 2,
    this.fmtn = 'na',
    List<String>? pstart,
    this.themeId = 'sepia',
  }) : pstart = pstart ?? ['01-15', '04-06', '07-06', '09-28'];

  factory AppSettings.fromJson(Map<String, dynamic>? j) {
    if (j == null) return AppSettings();
    String th = 'sepia';
    if (j['tema'] is Map && j['tema']['id'] != null) {
      final legacy = j['tema']['id'].toString();
      if (legacy == 'oscuro') {
        th = 'oscuro';
      } else if (legacy == 'claro') {
        th = 'claro';
      } else if (legacy == 'alto' || legacy == 'contraste') {
        th = 'contraste';
      } else {
        th = 'sepia';
      }
    } else if (j['themeId'] != null) {
      th = j['themeId'].toString();
    }
    final rawPstart = (j['pstart'] is List)
        ? (j['pstart'] as List).map((e) => e.toString()).toList()
        : null;
    return AppSettings(
      docente: (j['docente'] ?? '').toString(),
      asignatura: (j['asignatura'] ?? '').toString(),
      institucion: (j['institucion'] ?? '').toString(),
      period: (j['period'] is num) ? (j['period'] as num).toInt().clamp(1, 6) : 4,
      nper: (j['nper'] is num) ? (j['nper'] as num).toInt().clamp(1, 6) : 4,
      pass: (j['pass'] is num) ? (j['pass'] as num).toDouble() : 3.0,
      absMin: (j['absMin'] is num) ? (j['absMin'] as num).toDouble() : 1.0,
      salonCols:
          (j['salonCols'] is num) ? (j['salonCols'] as num).toInt().clamp(2, 8) : 4,
      orden: (j['orden'] == 'apellido') ? 'apellido' : 'nombre',
      nap: (j['nap'] is num && (j['nap'] as num).toInt() == 1) ? 1 : 2,
      fmtn: (j['fmtn'] == 'an') ? 'an' : 'na',
      pstart: (rawPstart != null && rawPstart.isNotEmpty) ? rawPstart : null,
      themeId: th,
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
        'salonCols': salonCols,
        'orden': orden,
        'nap': nap,
        'fmtn': fmtn,
        'pstart': pstart,
        'themeId': themeId,
      };
}

class AppState {
  int v;
  String year;
  Map<String, YearData> years;
  List<LabConfig> labs;
  AppSettings settings;

  AppState({
    this.v = 2,
    required this.year,
    required this.years,
    List<LabConfig>? labs,
    required this.settings,
  }) : labs = labs ?? defaultLabs();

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
    return AppState(
      v: 2,
      year: activeYear,
      years: years,
      labs: labs,
      settings: settings,
    );
  }

  Map<String, dynamic> toJson() => {
        'v': v,
        'year': year,
        'years': years.map((k, v) => MapEntry(k, v.toJson())),
        'labs': labs.map((l) => l.toJson()).toList(),
        'settings': settings.toJson(),
      };
}
