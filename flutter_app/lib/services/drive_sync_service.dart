import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';

class SyncAuth {
  String clientId;
  String clientSecret;
  String refreshToken;
  String accessToken;
  int expiresAt;
  String fileId;
  String mode; // pkce | device
  String tag;

  SyncAuth({
    this.clientId = '',
    this.clientSecret = '',
    this.refreshToken = '',
    this.accessToken = '',
    this.expiresAt = 0,
    this.fileId = '',
    this.mode = 'pkce',
    this.tag = '',
  });

  bool get isConnected => refreshToken.isNotEmpty;

  factory SyncAuth.fromJson(Map<String, dynamic>? j) {
    if (j == null) return SyncAuth();
    return SyncAuth(
      clientId: (j['cid'] ?? '').toString(),
      clientSecret: (j['sec'] ?? '').toString(),
      refreshToken: (j['rt'] ?? '').toString(),
      accessToken: (j['at'] ?? '').toString(),
      expiresAt: (j['exp'] is num) ? (j['exp'] as num).toInt() : 0,
      fileId: (j['fid'] ?? '').toString(),
      mode: (j['mode'] == 'device') ? 'device' : 'pkce',
      tag: (j['tag'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'cid': clientId,
        'sec': clientSecret,
        'rt': refreshToken,
        'at': accessToken,
        'exp': expiresAt,
        'fid': fileId,
        'mode': mode,
        'tag': tag,
      };
}

class SyncMeta {
  Map<String, List<dynamic>> items; // key -> [hash, ts, del(0|1), syncedTs]
  int lastSync;
  bool initialized;
  bool dirty;
  String devId;
  int skewMs;
  int hlc;
  String remoteRev;
  List<Map<String, dynamic>> conflicts;
  List<Map<String, dynamic>> log;

  SyncMeta({
    Map<String, List<dynamic>>? items,
    this.lastSync = 0,
    this.initialized = false,
    this.dirty = false,
    String? devId,
    this.skewMs = 0,
    this.hlc = 0,
    this.remoteRev = '',
    List<Map<String, dynamic>>? conflicts,
    List<Map<String, dynamic>>? log,
  })  : items = items ?? {},
        devId = devId ?? 'df_${genUid()}',
        conflicts = conflicts ?? [],
        log = log ?? [];

  factory SyncMeta.fromJson(Map<String, dynamic>? j) {
    if (j == null) return SyncMeta();
    final map = <String, List<dynamic>>{};
    if (j['m'] is Map) {
      (j['m'] as Map).forEach((k, v) {
        if (v is List) map[k.toString()] = List<dynamic>.from(v);
      });
    }
    return SyncMeta(
      items: map,
      lastSync: (j['last'] is num) ? (j['last'] as num).toInt() : 0,
      initialized: j['init'] == 1 || j['init'] == true,
      dirty: j['dirty'] == true,
      devId: (j['devId'] ?? '').toString().isNotEmpty
          ? j['devId'].toString()
          : 'df_${genUid()}',
      skewMs: (j['skew'] is num) ? (j['skew'] as num).toInt() : 0,
      hlc: (j['hlc'] is num) ? (j['hlc'] as num).toInt() : 0,
      remoteRev: (j['remoteRev'] ?? '').toString(),
      conflicts: (j['conflicts'] is List)
          ? (j['conflicts'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : [],
      log: (j['log'] is List)
          ? (j['log'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'm': items,
        'last': lastSync,
        'init': initialized ? 1 : 0,
        'dirty': dirty,
        'devId': devId,
        'skew': skewMs,
        'hlc': hlc,
        'remoteRev': remoteRev,
        'conflicts': conflicts.take(30).toList(),
        'log': log.take(20).toList(),
      };
}

class SyncRunResult {
  final String status; // ok | noop
  final int adopted;
  final bool uploaded;
  final int conflicts;
  final int dedup;

  const SyncRunResult({
    required this.status,
    this.adopted = 0,
    this.uploaded = false,
    this.conflicts = 0,
    this.dedup = 0,
  });
}

/// Motor de sincronización Google Drive 100 % compatible con `www/sync-core.js` (v2).
class DriveSyncService {
  static const String scope = 'https://www.googleapis.com/auth/drive.file';
  static const String folderName = 'Cuaderno del docente';
  static const List<String> syncedSettings = [
    'docente',
    'asignatura',
    'institucion',
    'period',
    'nper',
    'pass',
    'umbral',
    'pais',
    'pstart',
    'absMin',
    'salonCols',
    'orden',
    'nap',
    'fmtn',
    'pdfObs',
    'scale',
  ];

  static String cleanSyncTag(String raw) {
    const map = {
      'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
    };
    var s = raw.toLowerCase();
    map.forEach((k, v) => s = s.replaceAll(k, v));
    s = s.replaceAll(RegExp(r'[^a-z0-9_-]+'), '-');
    s = s.replaceAll(RegExp(r'^-+|-+$'), '');
    return s.length > 32 ? s.substring(0, 32) : s;
  }

  static String syncFileName(String profileId, String tag) {
    final cleaned = cleanSyncTag(tag);
    if (cleaned.isNotEmpty) {
      return 'Cuaderno del docente - sincronización ($cleaned).json';
    }
    if (profileId == 'main') {
      return 'Cuaderno del docente - sincronización.json';
    }
    return 'Cuaderno del docente - sincronización ($profileId).json';
  }

  static String encodeConfig(SyncAuth auth) {
    final payload = jsonEncode({
      'v': 1,
      'cid': auth.clientId.trim(),
      'sec': auth.clientSecret.trim(),
      'mode': auth.mode,
      'tag': cleanSyncTag(auth.tag),
    });
    return 'CD-SYNC:${base64Encode(utf8.encode(payload))}';
  }

  static SyncAuth decodeConfig(String code) {
    final raw = code.trim();
    if (!raw.startsWith('CD-SYNC:')) {
      throw const FormatException('El código debe empezar por CD-SYNC:');
    }
    final decoded = utf8.decode(base64Decode(raw.substring(8).trim()));
    final j = jsonDecode(decoded);
    if (j is! Map || (j['cid'] ?? '').toString().trim().isEmpty) {
      throw const FormatException('Código de configuración incompleto.');
    }
    return SyncAuth(
      clientId: j['cid'].toString().trim(),
      clientSecret: (j['sec'] ?? '').toString().trim(),
      mode: j['mode'] == 'device' ? 'device' : 'pkce',
      tag: cleanSyncTag((j['tag'] ?? '').toString()),
    );
  }

  static ({String verifier, String challenge, String method}) pkcePair() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final verifier = base64UrlEncode(bytes).replaceAll('=', '');
    final digest = sha256.convert(utf8.encode(verifier)).bytes;
    final challenge = base64UrlEncode(digest).replaceAll('=', '');
    return (verifier: verifier, challenge: challenge, method: 'S256');
  }

  static String hashString(String s) {
    return sha256.convert(utf8.encode(s)).toString().substring(0, 16);
  }

  static int hlcNow(SyncMeta sm, [int? nowMs]) {
    final raw = (nowMs ?? DateTime.now().millisecondsSinceEpoch) + sm.skewMs;
    final next = max(raw, sm.hlc + 1);
    sm.hlc = next;
    return next;
  }

  static void updateClockSkew(
    SyncMeta sm,
    String? dateHeader, [
    int? nowMs,
  ]) {
    if (dateHeader == null || dateHeader.isEmpty) return;
    try {
      final srv = HttpDate.parse(dateHeader).millisecondsSinceEpoch;
      final local = nowMs ?? DateTime.now().millisecondsSinceEpoch;
      final diff = srv - local;
      sm.skewMs = diff.abs() > 2000 ? diff : 0;
      if (srv > sm.hlc) sm.hlc = srv;
    } catch (_) {}
  }

  static String describeKey(String key) {
    if (key.startsWith('Y:')) return 'Año lectivo ${key.substring(2)}';
    final idx = key.indexOf('§');
    final yr = idx > 0 ? '${key.substring(0, idx)} · ' : '';
    final k = idx > 0 ? key.substring(idx + 1) : key;
    if (k.isEmpty) return '${yr}Dato';
    const map = {
      'c': 'Curso',
      's': 'Estudiante',
      'k': 'Categoría',
      'a': 'Actividad',
      'g': 'Nota',
      'm': 'No entregó',
      'b': 'No presente',
      'x': 'Exención',
      'r': 'Nivelación',
      'h': 'Horario',
      'n': 'Planeación',
      'o': 'Observador',
      't': 'Asistencia',
      'y': 'Distribución',
      'u': 'Grupos',
      'l': 'Laboratorio',
      'p': 'Plantilla',
      'q': 'Rúbrica',
      'e': 'Eval. rúbrica',
      'd': 'Corrección/Niv.',
      'v': 'Nota comentada',
      'w': 'Comentario periodo',
      'i': 'Conteo',
      'f': 'Diario de clase',
      'j': 'Día inhábil',
      'C': 'Criterio/Comp.',
      'z': 'Ajuste',
    };
    return '$yr${map[k[0]] ?? "Dato"}';
  }

  static Map<String, String> flattenState(AppState state) {
    final out = <String, String>{};
    void put(String k, dynamic v) => out[k] = jsonEncode(v);

    state.years.forEach((y, d) {
      put('Y:$y', 1);
      final p = '$y§';
      for (final c in d.courses) {
        put('${p}c:${c.id}', c.toJson());
      }
      for (final s in d.students) {
        put('${p}s:${s.id}', s.toJson());
      }
      d.categories.forEach((cid, list) {
        for (final k in list) {
          put('${p}k:$cid|${k.id}', k.toJson());
        }
      });
      for (final a in d.activities) {
        put('${p}a:${a.id}', a.toJson());
      }
      d.grades.forEach((k, v) => put('${p}g:$k', v));
      d.missing.forEach((k, v) {
        if (v) put('${p}m:$k', 1);
      });
      d.absent.forEach((k, v) => put('${p}b:$k', v));
      d.exempt.forEach((k, v) => put('${p}x:$k', v.toJson()));
      for (final r in d.recoveries) {
        put('${p}r:${r.id}', r.toJson());
      }
      for (final b in d.sched) {
        put('${p}h:${b.id}', b.toJson());
      }
      for (final q in d.plan) {
        put('${p}n:${q.id}', q.toJson());
      }
      for (final o in d.obs) {
        put('${p}o:${o.id}', o.toJson());
      }
      d.att.forEach((cid, dates) {
        dates.forEach((dt, stus) {
          stus.forEach((sid, entry) {
            put('${p}t:$cid|$dt|$sid', entry.toJson());
          });
        });
      });
      d.layouts.forEach((k, v) => put('${p}y:$k', v));
      d.groups.forEach((k, v) => put('${p}u:$k', v.toJson()));
      d.rubricEvals.forEach((k, v) => put('${p}e:$k', v.toJson()));
      d.gradeMods.forEach((k, v) => put('${p}d:$k', v.toJson()));
      d.gradeNotes.forEach((k, v) => put('${p}v:$k', v));
      d.periodComments.forEach((k, v) => put('${p}w:$k', v));
      d.activityCounts.forEach((k, v) => put('${p}i:$k', v));
      for (final entry in d.journal) {
        put('${p}f:${entry.id}', entry.toJson());
      }
      for (final h in d.holidays) {
        put('${p}j:${h.date}', h.toJson());
      }
    });

    for (final l in state.labs) {
      put('l:${l.id}', l.toJson());
    }
    for (final r in state.rubrics) {
      put('q:${r.id}', r.toJson());
    }
    for (final cr in state.criteria) {
      put('C:${cr.id}', cr.toJson());
    }
    state.templates.forEach((k, v) => put('p:$k', v));

    final setJson = state.settings.toJson();
    for (final k in syncedSettings) {
      if (setJson.containsKey(k)) put('z:$k', setJson[k]);
    }
    return out;
  }

  static void applyItem(AppState state, String key, dynamic val, bool del) {
    if (key.startsWith('Y:')) {
      final y = key.substring(2);
      if (del) {
        if (state.years.containsKey(y) && state.years.length > 1) {
          state.years.remove(y);
          if (state.year == y) {
            final sorted = state.years.keys.toList()..sort();
            state.year = sorted.last;
          }
        }
      } else {
        state.years.putIfAbsent(y, () => YearData());
      }
      return;
    }

    final idx = key.indexOf('§');
    YearData? d;
    var k = key;
    if (idx > 0) {
      final y = key.substring(0, idx);
      k = key.substring(idx + 1);
      if (del && !state.years.containsKey(y)) return;
      d = state.years.putIfAbsent(y, () => YearData());
    }
    if (k.length < 3) return;
    final t = k[0];
    final r = k.substring(2);

    void upsert<T>(
      List<T> list,
      String Function(T) getId,
      T Function(Map<String, dynamic>) fromMap,
    ) {
      final pos = list.indexWhere((e) => getId(e) == r);
      if (del) {
        if (pos >= 0) list.removeAt(pos);
      } else if (val is Map) {
        final item = fromMap(Map<String, dynamic>.from(val));
        if (pos >= 0) {
          list[pos] = item;
        } else {
          list.add(item);
        }
      }
    }

    if (t == 'l') {
      upsert(state.labs, (e) => e.id, LabConfig.fromJson);
      return;
    }
    if (t == 'q') {
      upsert(state.rubrics, (e) => e.id, Rubric.fromJson);
      return;
    }
    if (t == 'C') {
      upsert(state.criteria, (e) => e.id, EvalCriterion.fromJson);
      return;
    }
    if (t == 'p') {
      if (del) {
        state.templates.remove(r);
      } else if (val != null) {
        state.templates[r] = val.toString();
      }
      return;
    }
    if (t == 'z') {
      if (del) return;
      final cur = state.settings.toJson();
      cur[r] = val;
      state.settings = AppSettings.fromJson(cur);
      return;
    }
    if (d == null) return;

    switch (t) {
      case 'c':
        upsert(d.courses, (e) => e.id, Course.fromJson);
        break;
      case 's':
        upsert(d.students, (e) => e.id, Student.fromJson);
        break;
      case 'a':
        upsert(d.activities, (e) => e.id, Activity.fromJson);
        break;
      case 'r':
        upsert(d.recoveries, (e) => e.id, Recovery.fromJson);
        break;
      case 'h':
        upsert(d.sched, (e) => e.id, ScheduleBlock.fromJson);
        break;
      case 'n':
        upsert(d.plan, (e) => e.id, PlanItem.fromJson);
        break;
      case 'o':
        upsert(d.obs, (e) => e.id, Observation.fromJson);
        break;
      case 'k':
        final q = r.split('|');
        if (q.length == 2) {
          final list = d.categories.putIfAbsent(q[0], () => []);
          final pos = list.indexWhere((e) => e.id == q[1]);
          if (del) {
            if (pos >= 0) list.removeAt(pos);
          } else if (val is Map) {
            final item = GradeCategory.fromJson(Map<String, dynamic>.from(val));
            if (pos >= 0) {
              list[pos] = item;
            } else {
              list.add(item);
            }
          }
        }
        break;
      case 'g':
        if (del) {
          d.grades.remove(r);
        } else if (val is num) {
          d.grades[r] = val.toDouble();
        }
        break;
      case 'm':
        if (del) {
          d.missing.remove(r);
        } else {
          d.missing[r] = val == true || val == 1;
        }
        break;
      case 'b':
        if (del) {
          d.absent.remove(r);
        } else if (val is num) {
          d.absent[r] = val.toInt();
        }
        break;
      case 'x':
        if (del) {
          d.exempt.remove(r);
        } else if (val is Map) {
          d.exempt[r] = Exemption.fromJson(Map<String, dynamic>.from(val));
        }
        break;
      case 't':
        final q = r.split('|');
        if (q.length == 3) {
          if (del) {
            d.att[q[0]]?[q[1]]?.remove(q[2]);
          } else if (val is Map) {
            d.att
                .putIfAbsent(q[0], () => {})
                .putIfAbsent(q[1], () => {})[q[2]] =
                AttendanceEntry.fromJson(Map<String, dynamic>.from(val));
          }
        }
        break;
      case 'y':
        if (del) {
          d.layouts.remove(r);
        } else if (val is List) {
          d.layouts[r] = val.map((e) => e?.toString()).toList();
        }
        break;
      case 'u':
        if (del) {
          d.groups.remove(r);
        } else if (val is Map) {
          d.groups[r] = CourseGroups.fromJson(Map<String, dynamic>.from(val));
        }
        break;
      case 'e':
        if (del) {
          d.rubricEvals.remove(r);
        } else if (val is Map) {
          d.rubricEvals[r] =
              RubricEval.fromJson(Map<String, dynamic>.from(val));
        }
        break;
      case 'd':
        if (del) {
          d.gradeMods.remove(r);
        } else if (val is Map) {
          d.gradeMods[r] = GradeMod.fromJson(Map<String, dynamic>.from(val));
        }
        break;
      case 'v':
        if (del || val == null || val.toString().trim().isEmpty) {
          d.gradeNotes.remove(r);
        } else {
          d.gradeNotes[r] = val.toString();
        }
        break;
      case 'w':
        if (del || val == null || val.toString().trim().isEmpty) {
          d.periodComments.remove(r);
        } else {
          d.periodComments[r] = val.toString();
        }
        break;
      case 'i':
        if (del) {
          d.activityCounts.remove(r);
        } else if (val is num) {
          d.activityCounts[r] = val.toInt();
        }
        break;
      case 'f':
        upsert(d.journal, (e) => e.id, ClassJournalEntry.fromJson);
        break;
      case 'j':
        upsert(d.holidays, (e) => e.date, HolidayEntry.fromJson);
        break;
    }
  }

  static int diffLocal(AppState state, SyncMeta sm, [int? nowMs]) {
    final flat = flattenState(state);
    final ts = hlcNow(sm, nowMs);
    var changed = 0;

    flat.forEach((k, jsonVal) {
      final h = hashString(jsonVal);
      final e = sm.items[k];
      if (e == null || e[2] == 1 || e[0] != h) {
        final prevSynced = (e != null && e.length > 3) ? e[3] : 0;
        sm.items[k] = [h, ts, 0, prevSynced];
        changed++;
      }
    });

    final delTs = hlcNow(sm, nowMs);
    for (final k in sm.items.keys.toList()) {
      final e = sm.items[k]!;
      if (!flat.containsKey(k) && e[2] != 1) {
        final prevSynced = e.length > 3 ? e[3] : 0;
        sm.items[k] = [e[0], delTs, 1, prevSynced];
        changed++;
      }
    }

    if (changed > 0) sm.dirty = true;
    return changed;
  }

  static ({
    int adopted,
    bool needUpload,
    List<Map<String, dynamic>> conflicts,
    Map<String, dynamic> payload,
  }) computeMerge(
    AppState state,
    SyncMeta sm,
    Map<String, dynamic>? remoteDoc, [
    int? nowMs,
  ]) {
    diffLocal(state, sm, nowMs);
    final flat = flattenState(state);
    final remoteItems = (remoteDoc != null && remoteDoc['items'] is Map)
        ? Map<String, dynamic>.from(remoteDoc['items'] as Map)
        : <String, dynamic>{};

    var adopted = 0;
    var needUpload = remoteDoc == null;
    final conflicts = <Map<String, dynamic>>[];

    final allKeys = <String>{...sm.items.keys, ...remoteItems.keys};
    for (final k in allKeys) {
      final loc = sm.items[k];
      final remRaw = remoteItems[k];
      final rem = (remRaw is List && remRaw.length >= 2) ? remRaw : null;

      if (rem == null) {
        needUpload = true;
        continue;
      }

      final remTs = (rem[0] is num) ? (rem[0] as num).toInt() : 0;
      final remDel = rem.length > 2 && (rem[2] == 1 || rem[2] == true);
      final remVal = rem[1];
      if (remTs > sm.hlc) sm.hlc = remTs;

      if (loc == null) {
        applyItem(state, k, remVal, remDel);
        final h = remDel ? '' : hashString(jsonEncode(remVal));
        sm.items[k] = [h, remTs, remDel ? 1 : 0, remTs];
        adopted++;
        continue;
      }

      final locTs = (loc[1] is num) ? (loc[1] as num).toInt() : 0;
      final locDel = loc[2] == 1;
      final locSynced =
          (loc.length > 3 && loc[3] is num) ? (loc[3] as num).toInt() : 0;
      final remHash = remDel ? '' : hashString(jsonEncode(remVal));
      final sameContent = (locDel == remDel) && (locDel || loc[0] == remHash);

      if (sameContent) {
        final maxTs = max(locTs, remTs);
        sm.items[k] = [loc[0], maxTs, locDel ? 1 : 0, maxTs];
        continue;
      }

      final bothEdited = locSynced > 0 && locTs > locSynced && remTs > locSynced;
      if (remTs > locTs) {
        applyItem(state, k, remVal, remDel);
        sm.items[k] = [remHash, remTs, remDel ? 1 : 0, remTs];
        adopted++;
        if (bothEdited) {
          conflicts.add({
            'at': nowMs ?? DateTime.now().millisecondsSinceEpoch,
            'key': k,
            'label': describeKey(k),
            'winner': 'remote',
          });
        }
      } else {
        needUpload = true;
        if (bothEdited) {
          conflicts.add({
            'at': nowMs ?? DateTime.now().millisecondsSinceEpoch,
            'key': k,
            'label': describeKey(k),
            'winner': 'local',
          });
        }
      }
    }

    // Construye payload v2 compatible con www/sync-core.js
    final updatedFlat = flattenState(state);
    final outItems = <String, List<dynamic>>{};
    sm.items.forEach((k, meta) {
      final del = meta[2] == 1;
      final ts = meta[1];
      if (del) {
        outItems[k] = [ts, null, 1, sm.devId];
      } else if (updatedFlat.containsKey(k)) {
        outItems[k] = [ts, jsonDecode(updatedFlat[k]!), 0, sm.devId];
      }
    });

    final payload = {
      'v': 2,
      'app': 'cuaderno-docente',
      'at': nowMs ?? DateTime.now().millisecondsSinceEpoch,
      'dev': sm.devId,
      'items': outItems,
    };

    if (conflicts.isNotEmpty) {
      sm.conflicts = [...conflicts, ...sm.conflicts].take(30).toList();
    }

    return (
      adopted: adopted,
      needUpload: needUpload || flat.length != updatedFlat.length,
      conflicts: conflicts,
      payload: payload,
    );
  }

  static HttpServer? _activeAuthServer;

  static Future<void> cancelPkceLoopback() async {
    final s = _activeAuthServer;
    _activeAuthServer = null;
    if (s != null) {
      try {
        await s.close(force: true);
      } catch (_) {}
    }
  }

  static String _callbackHtml({
    required bool ok,
    required String message,
    required bool isAndroid,
  }) {
    final color = ok ? '#0B6B55' : '#A12A2A';
    final bgBadge = ok ? '#E3F5EE' : '#FDE8E8';
    final iconSvg = ok
        ? '<svg width="42" height="42" viewBox="0 0 24 24" fill="none" stroke="$color" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>'
        : '<svg width="42" height="42" viewBox="0 0 24 24" fill="none" stroke="$color" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>';
    final title = ok ? '¡Cuenta conectada con éxito!' : 'No se pudo completar la conexión';
    final autoScript = isAndroid
        ? "<script>setTimeout(function(){location.href='cuadernodocente://oauth-done';},150);</script>"
        : (ok
            ? '<script>setTimeout(function(){try{window.close();}catch(e){}},1200);</script>'
            : '');
    final actionBtn = isAndroid
        ? '<a href="cuadernodocente://oauth-done" style="display:inline-block;margin-top:18px;padding:13px 24px;background:$color;color:#fff;border-radius:12px;text-decoration:none;font-weight:700;font-size:15px">Volver a Cuaderno del docente</a>'
        : '<button onclick="window.close()" style="margin-top:18px;padding:11px 22px;background:$color;color:#fff;border:none;border-radius:10px;font-weight:700;font-size:14px;cursor:pointer">Cerrar esta pestaña</button>'
            '<p style="margin-top:10px;font-size:12px;color:#6B7D77">Si el navegador no cierra la pestaña automáticamente, puedes cerrarla y volver a la app.</p>';
    final safeMsg = message
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
    return '<!doctype html><html lang="es"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>$title</title>$autoScript</head>'
        '<body style="margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;font-family:system-ui,-apple-system,sans-serif;background:#F3F5F8;color:#17242A;padding:20px">'
        '<div style="background:#fff;border:1px solid #DDE3EA;border-radius:20px;padding:32px 24px;max-width:420px;width:100%;text-align:center;box-shadow:0 8px 28px rgba(0,0,0,.06)">'
        '<div style="width:74px;height:74px;margin:0 auto 16px;border-radius:50%;background:$bgBadge;display:flex;align-items:center;justify-content:center">$iconSvg</div>'
        '<h2 style="margin:0 0 10px;color:$color;font-size:21px">$title</h2>'
        '<p style="margin:0;color:#475569;line-height:1.55;font-size:15px">$safeMsg</p>'
        '$actionBtn</div></body></html>';
  }

  /// Flujo OAuth 2.0 + PKCE loopback en `127.0.0.1` (funciona en Android, Windows y Linux).
  static Future<SyncAuth> connectPkceLoopback(
    SyncAuth auth, {
    http.Client? client,
    Future<void> Function(Uri authUri)? onLaunchUrl,
  }) async {
    final cid = auth.clientId.trim();
    final sec = auth.clientSecret.trim();
    if (cid.isEmpty) {
      throw Exception('Escribe el ID de cliente OAuth de Google.');
    }

    await cancelPkceLoopback();
    final pkce = pkcePair();
    final stateTok = genUid();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _activeAuthServer = server;
    final redirectUri = 'http://127.0.0.1:${server.port}/callback';
    final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': cid,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': scope,
      'code_challenge': pkce.challenge,
      'code_challenge_method': pkce.method,
      'access_type': 'offline',
      'prompt': 'consent',
      'state': stateTok,
    });

    try {
      if (onLaunchUrl != null) {
        await onLaunchUrl(authUri);
      } else if (Platform.isAndroid) {
        // En Android usa Chrome Custom Tabs para que el redirect HTTP 302 cierre
        // automáticamente la pestaña y devuelva el foco a Cuaderno del docente.
        var launched = false;
        try {
          launched = await launchUrl(authUri, mode: LaunchMode.inAppBrowserView);
        } catch (_) {}
        if (!launched) {
          launched =
              await launchUrl(authUri, mode: LaunchMode.externalApplication);
        }
        if (!launched) {
          throw Exception('No se pudo abrir el navegador para iniciar sesión.');
        }
      } else {
        final launched =
            await launchUrl(authUri, mode: LaunchMode.externalApplication);
        if (!launched) {
          throw Exception('No se pudo abrir el navegador para iniciar sesión.');
        }
      }

      HttpRequest? callbackReq;
      String? code;
      String? st;
      String? err;
      final deadline = DateTime.now().add(const Duration(minutes: 4));

      await for (final req in server.timeout(const Duration(minutes: 4))) {
        if (DateTime.now().isAfter(deadline)) {
          req.response.statusCode = HttpStatus.requestTimeout;
          await req.response.close();
          break;
        }
        if (req.uri.path != '/callback' && req.uri.path != '/oauth') {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
          continue;
        }
        callbackReq = req;
        code = req.uri.queryParameters['code'];
        st = req.uri.queryParameters['state'];
        err = req.uri.queryParameters['error'];
        break;
      }

      Future<void> finishBrowser({
        required bool ok,
        required String message,
      }) async {
        final req = callbackReq;
        if (req == null) return;
        callbackReq = null;
        if (Platform.isAndroid) {
          // HTTP 302 en la cadena de navegación hace que Android Custom Tabs
          // intercepte el deep link y cierre la pestaña automáticamente.
          req.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, 'cuadernodocente://oauth-done')
            ..headers.contentType = ContentType('text', 'html', charset: 'utf-8')
            ..write(_callbackHtml(ok: ok, message: message, isAndroid: true));
        } else {
          req.response
            ..statusCode = ok ? HttpStatus.ok : HttpStatus.badRequest
            ..headers.contentType = ContentType('text', 'html', charset: 'utf-8')
            ..write(_callbackHtml(ok: ok, message: message, isAndroid: false));
        }
        await req.response.close();
      }

      if (err != null) {
        final msg = 'Google canceló la autorización: $err';
        await finishBrowser(ok: false, message: msg);
        throw Exception(msg);
      }
      if (code == null || st != stateTok) {
        const msg = 'Autorización cancelada o respuesta inválida.';
        await finishBrowser(ok: false, message: msg);
        throw Exception(msg);
      }

      // Canjear el código ANTES de responder al navegador para mostrar una
      // confirmación 100 % real y verificada.
      final httpClient = client ?? http.Client();
      try {
        final resp = await httpClient
            .post(
              Uri.parse('https://oauth2.googleapis.com/token'),
              body: {
                'client_id': cid,
                if (sec.isNotEmpty) 'client_secret': sec,
                'code': code,
                'code_verifier': pkce.verifier,
                'redirect_uri': redirectUri,
                'grant_type': 'authorization_code',
              },
            )
            .timeout(const Duration(seconds: 25));
        final data = jsonDecode(resp.body);
        if (resp.statusCode != 200 || data is! Map || data['refresh_token'] == null) {
          final detail = data is Map
              ? (data['error_description'] ?? data['error'] ?? '').toString()
              : '';
          final msg = 'No se obtuvo refresh_token de Google (${resp.statusCode})'
              '${detail.isNotEmpty ? ": $detail" : "."}';
          await finishBrowser(ok: false, message: msg);
          throw Exception(msg);
        }
        auth.refreshToken = data['refresh_token'].toString();
        auth.accessToken = (data['access_token'] ?? '').toString();
        final expIn = (data['expires_in'] is num) ? (data['expires_in'] as num).toInt() : 3600;
        auth.expiresAt = DateTime.now().millisecondsSinceEpoch + expIn * 1000;
        auth.fileId = '';
        auth.mode = 'pkce';

        await finishBrowser(
          ok: true,
          message:
              'Tu cuenta de Google Drive ya quedó verificada y conectada con Cuaderno del docente. '
              'Ya puedes volver a la aplicación.',
        );
        return auth;
      } catch (e) {
        await finishBrowser(
          ok: false,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
        rethrow;
      } finally {
        if (client == null) httpClient.close();
      }
    } finally {
      if (identical(_activeAuthServer, server)) _activeAuthServer = null;
      await server.close(force: true);
    }
  }

  static Future<String> ensureAccessToken(
    SyncAuth auth,
    SyncMeta sm, {
    http.Client? client,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (auth.accessToken.isNotEmpty && auth.expiresAt > now + 60000) {
      return auth.accessToken;
    }
    final httpClient = client ?? http.Client();
    try {
      final resp = await httpClient
          .post(
            Uri.parse('https://oauth2.googleapis.com/token'),
            body: {
              'client_id': auth.clientId.trim(),
              if (auth.clientSecret.trim().isNotEmpty)
                'client_secret': auth.clientSecret.trim(),
              'refresh_token': auth.refreshToken,
              'grant_type': 'refresh_token',
            },
          )
          .timeout(const Duration(seconds: 25));
      updateClockSkew(sm, resp.headers['date']);
      final data = jsonDecode(resp.body);
      if (resp.statusCode != 200 || data is! Map || data['access_token'] == null) {
        if (data is Map && data['error'] == 'invalid_grant') {
          auth.refreshToken = '';
          auth.accessToken = '';
          throw Exception('La autorización venció. Vuelve a conectar Google.');
        }
        throw Exception('No se pudo renovar el token (${resp.statusCode}).');
      }
      auth.accessToken = data['access_token'].toString();
      final expIn = (data['expires_in'] is num) ? (data['expires_in'] as num).toInt() : 3600;
      auth.expiresAt = DateTime.now().millisecondsSinceEpoch + expIn * 1000;
      return auth.accessToken;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  static Future<SyncRunResult> runSync({
    required AppState state,
    required SyncAuth auth,
    required SyncMeta meta,
    required String fileName,
    bool force = false,
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final token = await ensureAccessToken(auth, meta, client: httpClient);
      final headers = {'Authorization': 'Bearer $token'};
      diffLocal(state, meta);

      // Buscar archivo(s) en Drive
      final q = "name='${fileName.replaceAll("'", "\\'")}' and trashed=false";
      final listUri = Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': q,
        'fields': 'files(id,name,modifiedTime,version,headRevisionId)',
        'orderBy': 'modifiedTime desc',
      });
      final listResp = await httpClient
          .get(listUri, headers: headers)
          .timeout(const Duration(seconds: 25));
      updateClockSkew(meta, listResp.headers['date']);
      if (listResp.statusCode != 200) {
        throw Exception('Error consultando Drive (${listResp.statusCode}).');
      }
      final files = ((jsonDecode(listResp.body)['files'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      Map<String, dynamic>? primaryMeta = files.isNotEmpty ? files.first : null;
      final rev = primaryMeta == null
          ? ''
          : (primaryMeta['headRevisionId'] ??
                  primaryMeta['version'] ??
                  primaryMeta['modifiedTime'] ??
                  '')
              .toString();

      // Verificación rápida noop
      if (!force &&
          meta.initialized &&
          !meta.dirty &&
          primaryMeta != null &&
          rev.isNotEmpty &&
          rev == meta.remoteRev) {
        meta.lastSync = DateTime.now().millisecondsSinceEpoch;
        return const SyncRunResult(status: 'noop');
      }

      Map<String, dynamic>? remoteDoc;
      if (primaryMeta != null) {
        auth.fileId = primaryMeta['id'].toString();
        final readResp = await httpClient
            .get(
              Uri.https(
                'www.googleapis.com',
                '/drive/v3/files/${auth.fileId}',
                {'alt': 'media'},
              ),
              headers: headers,
            )
            .timeout(const Duration(seconds: 25));
        if (readResp.statusCode == 200) {
          final parsed = jsonDecode(utf8.decode(readResp.bodyBytes));
          if (parsed is Map) remoteDoc = Map<String, dynamic>.from(parsed);
        }
      }

      final merged = computeMerge(state, meta, remoteDoc);
      var uploaded = false;

      if (merged.needUpload || primaryMeta == null) {
        final bodyJson = jsonEncode(merged.payload);
        if (auth.fileId.isNotEmpty) {
          final patchResp = await httpClient
              .patch(
                Uri.https(
                  'www.googleapis.com',
                  '/upload/drive/v3/files/${auth.fileId}',
                  {
                    'uploadType': 'media',
                    'fields': 'id,modifiedTime,version,headRevisionId',
                  },
                ),
                headers: {
                  ...headers,
                  'Content-Type': 'application/json; charset=utf-8',
                },
                body: utf8.encode(bodyJson),
              )
              .timeout(const Duration(seconds: 25));
          if (patchResp.statusCode != 200) {
            throw Exception('Error subiendo cambios (${patchResp.statusCode}).');
          }
          primaryMeta = Map<String, dynamic>.from(jsonDecode(patchResp.body) as Map);
          uploaded = true;
        } else {
          final folderId = await _ensureFolder(httpClient, headers);
          final boundary = 'cd_${genUid()}';
          final metaPart = jsonEncode({
            'name': fileName,
            'mimeType': 'application/json',
            if (folderId != null) 'parents': [folderId],
          });
          final multi = '--$boundary\r\n'
              'Content-Type: application/json; charset=UTF-8\r\n\r\n'
              '$metaPart\r\n'
              '--$boundary\r\n'
              'Content-Type: application/json; charset=UTF-8\r\n\r\n'
              '$bodyJson\r\n'
              '--$boundary--';
          final createResp = await httpClient
              .post(
                Uri.https(
                  'www.googleapis.com',
                  '/upload/drive/v3/files',
                  {
                    'uploadType': 'multipart',
                    'fields': 'id,modifiedTime,version,headRevisionId',
                  },
                ),
                headers: {
                  ...headers,
                  'Content-Type': 'multipart/related; boundary=$boundary',
                },
                body: utf8.encode(multi),
              )
              .timeout(const Duration(seconds: 25));
          if (createResp.statusCode != 200) {
            throw Exception(
                'Error creando archivo en Drive (${createResp.statusCode}).');
          }
          primaryMeta = Map<String, dynamic>.from(jsonDecode(createResp.body) as Map);
          auth.fileId = primaryMeta['id'].toString();
          uploaded = true;
        }
      }

      // Alinear syncedTs
      meta.items.forEach((k, v) {
        if (v.length >= 4) {
          v[3] = v[1];
        } else {
          v.add(v[1]);
        }
      });
      meta.initialized = true;
      meta.dirty = false;
      meta.lastSync = DateTime.now().millisecondsSinceEpoch;
      meta.remoteRev = (primaryMeta['headRevisionId'] ??
              primaryMeta['version'] ??
              primaryMeta['modifiedTime'] ??
              '')
          .toString();
      meta.log.insert(0, {
        'at': meta.lastSync,
        'kind': 'ok',
        'msg': '${merged.adopted > 0 ? "Recibidos ${merged.adopted}" : "Sin cambios entrantes"}'
            '${uploaded ? " · Subido a Drive" : ""}'
            '${merged.conflicts.isNotEmpty ? " · ${merged.conflicts.length} conflicto(s)" : ""}',
      });
      if (meta.log.length > 20) meta.log = meta.log.sublist(0, 20);

      return SyncRunResult(
        status: 'ok',
        adopted: merged.adopted,
        uploaded: uploaded,
        conflicts: merged.conflicts.length,
      );
    } finally {
      if (client == null) httpClient.close();
    }
  }

  static Future<String?> _ensureFolder(
    http.Client client,
    Map<String, String> headers, {
    String name = folderName,
    String? parentId,
  }) async {
    try {
      final parentFilter =
          parentId != null ? " and '$parentId' in parents" : '';
      final q =
          "name='${name.replaceAll("'", "\\'")}' and mimeType='application/vnd.google-apps.folder' and trashed=false$parentFilter";
      final r = await client.get(
        Uri.https('www.googleapis.com', '/drive/v3/files', {
          'q': q,
          'fields': 'files(id)',
        }),
        headers: headers,
      );
      if (r.statusCode == 200) {
        final list = (jsonDecode(r.body)['files'] as List?) ?? const [];
        if (list.isNotEmpty && list.first is Map) {
          return list.first['id'].toString();
        }
      }
      final cr = await client.post(
        Uri.https('www.googleapis.com', '/drive/v3/files', {'fields': 'id'}),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'mimeType': 'application/vnd.google-apps.folder',
          if (parentId != null) 'parents': [parentId],
        }),
      );
      if (cr.statusCode == 200) return jsonDecode(cr.body)['id']?.toString();
    } catch (_) {}
    return null;
  }

  /// Sube un archivo binario (foto de estudiante o adjunto) a la carpeta
  /// `Cuaderno del docente / Adjuntos` en Google Drive y devuelve su `fileId`.
  static Future<String> uploadMediaFile({
    required SyncAuth auth,
    required SyncMeta meta,
    required String remoteName,
    required List<int> bytes,
    String mimeType = 'application/octet-stream',
    String? existingFileId,
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final token = await ensureAccessToken(auth, meta, client: httpClient);
      final headers = {'Authorization': 'Bearer $token'};
      if (existingFileId != null && existingFileId.isNotEmpty) {
        final patchResp = await httpClient
            .patch(
              Uri.https(
                'www.googleapis.com',
                '/upload/drive/v3/files/$existingFileId',
                {'uploadType': 'media', 'fields': 'id'},
              ),
              headers: {...headers, 'Content-Type': mimeType},
              body: bytes,
            )
            .timeout(const Duration(seconds: 45));
        if (patchResp.statusCode == 200) {
          return jsonDecode(patchResp.body)['id'].toString();
        }
      }

      final rootId = await _ensureFolder(httpClient, headers);
      final mediaFolderId = rootId == null
          ? null
          : await _ensureFolder(
              httpClient,
              headers,
              name: 'Adjuntos',
              parentId: rootId,
            );

      final boundary = 'cdm_${genUid()}';
      final metaPart = jsonEncode({
        'name': remoteName,
        'mimeType': mimeType,
        if (mediaFolderId != null) 'parents': [mediaFolderId],
      });
      final bodyBytes = <int>[
        ...utf8.encode('--$boundary\r\n'
            'Content-Type: application/json; charset=UTF-8\r\n\r\n'
            '$metaPart\r\n'
            '--$boundary\r\n'
            'Content-Type: $mimeType\r\n\r\n'),
        ...bytes,
        ...utf8.encode('\r\n--$boundary--'),
      ];
      final createResp = await httpClient
          .post(
            Uri.https(
              'www.googleapis.com',
              '/upload/drive/v3/files',
              {'uploadType': 'multipart', 'fields': 'id'},
            ),
            headers: {
              ...headers,
              'Content-Type': 'multipart/related; boundary=$boundary',
            },
            body: bodyBytes,
          )
          .timeout(const Duration(seconds: 45));
      if (createResp.statusCode != 200) {
        throw Exception(
          'No se pudo subir el archivo a Drive (${createResp.statusCode}).',
        );
      }
      return jsonDecode(createResp.body)['id'].toString();
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Descarga un archivo binario previamente subido a Google Drive por su `fileId`.
  static Future<List<int>> downloadMediaFile({
    required SyncAuth auth,
    required SyncMeta meta,
    required String driveFileId,
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final token = await ensureAccessToken(auth, meta, client: httpClient);
      final resp = await httpClient
          .get(
            Uri.https(
              'www.googleapis.com',
              '/drive/v3/files/$driveFileId',
              {'alt': 'media'},
            ),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 45));
      if (resp.statusCode != 200) {
        throw Exception(
          'No se pudo descargar el archivo desde Drive (${resp.statusCode}).',
        );
      }
      return resp.bodyBytes;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
