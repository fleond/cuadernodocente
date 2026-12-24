/* Motor de sincronización en línea (Google Drive) + utilidades PKCE y resolución de conflictos.
 * Diseñado sin dependencias externas para ejecutarse en navegador, Electron, Capacitor y Node.js (pruebas CI). */
(function (root) {
  'use strict';

  const SYNC_SCOPE = 'https://www.googleapis.com/auth/drive.file';
  const DR_URL = 'https://www.googleapis.com/drive/v3/files';
  const UP_URL = 'https://www.googleapis.com/upload/drive/v3/files';
  const FOLDER_NAME = 'Cuaderno del docente';
  const FOLDER_MIME = 'application/vnd.google-apps.folder';
  const MAX_CONFLICTS = 30;
  const MAX_LOG = 20;
  const TOMBSTONE_DAYS = 120;

  // Ajustes compartidos entre dispositivos (tema y copias locales quedan por dispositivo)
  const SSET = [
    'orden', 'nap', 'fmtn', 'docente', 'asignatura', 'institucion',
    'pass', 'absMin', 'umbral', 'pais', 'nper', 'pstart',
    'salonCols', 'avisos', 'hor', 'pdoc', 'pdfObs'
  ];

  function genId(len) {
    len = len || 12;
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    const out = [];
    const c = (typeof crypto !== 'undefined' && crypto) || null;
    if (c && c.getRandomValues) {
      const buf = new Uint8Array(len);
      c.getRandomValues(buf);
      for (let i = 0; i < len; i++) out.push(chars[buf[i] % chars.length]);
    } else {
      for (let i = 0; i < len; i++) out.push(chars[Math.floor(Math.random() * chars.length)]);
    }
    return out.join('');
  }

  function hsh(t) {
    let h = 5381;
    for (let i = 0; i < t.length; i++) h = ((h << 5) + h + t.charCodeAt(i)) | 0;
    return (h >>> 0).toString(36) + t.length.toString(36);
  }

  function cleanSyncTag(tag) {
    return String(tag || '')
      .normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .toLowerCase()
      .replace(/[^a-z0-9_-]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 32);
  }

  function syncFileName(pid, syncTag) {
    const tag = cleanSyncTag(syncTag);
    if (tag) return 'Cuaderno del docente - sincronización ' + tag + '.json';
    return pid === 'main'
      ? 'Cuaderno del docente - sincronización.json'
      : 'Cuaderno del docente - sincronización ' + pid + '.json';
  }

  function b64url(bytes) {
    let bin = '';
    for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    const b64 = (typeof btoa === 'function')
      ? btoa(bin)
      : Buffer.from(bytes).toString('base64');
    return b64.replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }

  async function pkcePair() {
    const bytes = new Uint8Array(32);
    if (typeof crypto !== 'undefined' && crypto.getRandomValues) {
      crypto.getRandomValues(bytes);
    } else if (typeof require === 'function') {
      const nc = require('crypto');
      const rb = nc.randomBytes(32);
      for (let i = 0; i < 32; i++) bytes[i] = rb[i];
    } else {
      for (let i = 0; i < 32; i++) bytes[i] = Math.floor(Math.random() * 256);
    }
    const verifier = b64url(bytes);
    let challenge;
    if (typeof crypto !== 'undefined' && crypto.subtle && typeof TextEncoder !== 'undefined') {
      const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier));
      challenge = b64url(new Uint8Array(digest));
    } else if (typeof require === 'function') {
      const nc = require('crypto');
      challenge = b64url(nc.createHash('sha256').update(verifier).digest());
    } else {
      throw new Error('SHA-256 no disponible en este entorno');
    }
    return { verifier: verifier, challenge: challenge, method: 'S256' };
  }

  function buildAuthUrl(opts) {
    const params = new URLSearchParams({
      client_id: opts.clientId,
      redirect_uri: opts.redirectUri,
      response_type: 'code',
      scope: opts.scope || SYNC_SCOPE,
      access_type: 'offline',
      prompt: 'consent',
      code_challenge: opts.challenge,
      code_challenge_method: opts.method || 'S256',
      state: opts.state
    });
    return 'https://accounts.google.com/o/oauth2/v2/auth?' + params.toString();
  }

  // Código compacto para transferir credenciales (ID, secreto, modo y etiqueta de perfil) a un 2.º dispositivo
  function encodeConfig(cfg) {
    const payload = {
      v: 1,
      cid: String(cfg.cid || '').trim(),
      sec: String(cfg.sec || '').trim(),
      mode: cfg.mode || 'pkce',
      tag: cleanSyncTag(cfg.tag || '')
    };
    const json = JSON.stringify(payload);
    const bytes = (typeof TextEncoder !== 'undefined')
      ? new TextEncoder().encode(json)
      : Buffer.from(json, 'utf8');
    return 'CD-SYNC:' + b64url(bytes);
  }

  function decodeConfig(code) {
    const raw = String(code || '').trim();
    if (!raw.startsWith('CD-SYNC:')) throw new Error('Código de configuración no válido');
    let b64 = raw.slice(8).replace(/-/g, '+').replace(/_/g, '/');
    while (b64.length % 4) b64 += '=';
    let json;
    if (typeof atob === 'function' && typeof TextDecoder !== 'undefined') {
      const bin = atob(b64);
      const u8 = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i);
      json = new TextDecoder().decode(u8);
    } else {
      json = Buffer.from(b64, 'base64').toString('utf8');
    }
    const o = JSON.parse(json);
    if (!o || !o.cid) throw new Error('El código no contiene un ID de cliente válido');
    return {
      cid: String(o.cid).trim(),
      sec: String(o.sec || '').trim(),
      mode: o.mode === 'device' ? 'device' : 'pkce',
      tag: cleanSyncTag(o.tag || '')
    };
  }

  function defaultMeta(prev) {
    const sm = prev && typeof prev === 'object' ? Object.assign({}, prev) : {};
    if (sm.v !== 2) {
      sm.m = {};
      sm.last = 0;
      sm.init = 0;
      sm.upg = prev && prev.init ? 1 : 0;
      sm.v = 2;
    }
    sm.m = sm.m && typeof sm.m === 'object' ? sm.m : {};
    sm.opt = Object.assign({ open: true, hide: true, live: true, every: 15 }, sm.opt || {});
    sm.devId = sm.devId || ('d_' + genId(10));
    sm.skew = typeof sm.skew === 'number' && isFinite(sm.skew) ? sm.skew : 0;
    sm.hlc = typeof sm.hlc === 'number' && isFinite(sm.hlc) ? sm.hlc : 0;
    sm.remoteRev = sm.remoteRev || '';
    sm.remoteMod = sm.remoteMod || '';
    sm.dirty = !!sm.dirty;
    sm.conflicts = Array.isArray(sm.conflicts) ? sm.conflicts.slice(0, MAX_CONFLICTS) : [];
    sm.log = Array.isArray(sm.log) ? sm.log.slice(0, MAX_LOG) : [];
    return sm;
  }

  // Reloj lógico híbrido: nunca retrocede y corrige desfases del reloj local usando la hora del servidor de Google
  function hlcNow(sm, nowMs) {
    const raw = (nowMs == null ? Date.now() : nowMs) + (sm.skew || 0);
    const next = Math.max(raw, (sm.hlc || 0) + 1);
    sm.hlc = next;
    return next;
  }

  function updateClockSkew(sm, serverDateHeader, nowMs) {
    if (!serverDateHeader) return;
    const srv = Date.parse(serverDateHeader);
    if (!isNaN(srv)) {
      const local = nowMs == null ? Date.now() : nowMs;
      const diff = srv - local;
      // Solo aplica ajuste si el desfase supera 2 segundos para evitar ruido de latencia
      sm.skew = Math.abs(diff) > 2000 ? diff : 0;
      if (srv > (sm.hlc || 0)) sm.hlc = srv;
    }
  }

  function flattenState(S) {
    const F = {};
    const put = function (k, v) { F[k] = JSON.stringify(v); };
    Object.keys(S.years || {}).forEach(function (y) {
      put('Y:' + y, 1);
      const D = S.years[y];
      const P = y + '§';
      (D.courses || []).forEach(function (c) { put(P + 'c:' + c.id, c); });
      (D.students || []).forEach(function (x) { put(P + 's:' + x.id, x); });
      Object.keys(D.categories || {}).forEach(function (cid) {
        (D.categories[cid] || []).forEach(function (k) { put(P + 'k:' + cid + '|' + k.id, k); });
      });
      (D.activities || []).forEach(function (a) { put(P + 'a:' + a.id, a); });
      Object.keys(D.grades || {}).forEach(function (k) { put(P + 'g:' + k, D.grades[k]); });
      Object.keys(D.missing || {}).forEach(function (k) { put(P + 'm:' + k, D.missing[k]); });
      Object.keys(D.absent || {}).forEach(function (k) { put(P + 'b:' + k, D.absent[k]); });
      Object.keys(D.exempt || {}).forEach(function (k) { put(P + 'x:' + k, D.exempt[k]); });
      (D.recoveries || []).forEach(function (r) { put(P + 'r:' + r.id, r); });
      (D.sched || []).forEach(function (b) { put(P + 'h:' + b.id, b); });
      (D.plan || []).forEach(function (q) { put(P + 'n:' + q.id, q); });
      (D.obs || []).forEach(function (o) { put(P + 'o:' + o.id, o); });
      Object.keys(D.att || {}).forEach(function (cid) {
        Object.keys(D.att[cid] || {}).forEach(function (dt) {
          Object.keys(D.att[cid][dt] || {}).forEach(function (sid) {
            put(P + 't:' + cid + '|' + dt + '|' + sid, D.att[cid][dt][sid]);
          });
        });
      });
      Object.keys(D.layouts || {}).forEach(function (k) { put(P + 'y:' + k, D.layouts[k]); });
      Object.keys(D.groups || {}).forEach(function (k) { put(P + 'u:' + k, D.groups[k]); });
    });
    (S.labs || []).forEach(function (l) { put('l:' + l.id, l); });
    Object.keys(S.templates || {}).forEach(function (k) { put('p:' + k, S.templates[k]); });
    SSET.forEach(function (k) {
      if (S.settings && S.settings[k] !== undefined) put('z:' + k, S.settings[k]);
    });
    return F;
  }

  function applyItem(S, key, val, del, helpers) {
    const yEmpty = helpers.yEmpty;
    const labFix = helpers.labFix;
    const onYearRemoved = helpers.onYearRemoved;

    if (key.slice(0, 2) === 'Y:') {
      const y = key.slice(2);
      if (del) {
        if (S.years[y] && Object.keys(S.years).length > 1) {
          const was = S.year === y;
          delete S.years[y];
          if (was) {
            S.year = Object.keys(S.years).sort().pop();
            if (onYearRemoved) onYearRemoved(y);
          }
        }
      } else if (!S.years[y]) {
        S.years[y] = yEmpty();
      }
      return;
    }

    const i = key.indexOf('§');
    let D = S;
    let k = key;
    if (i > 0) {
      const y = key.slice(0, i);
      k = key.slice(i + 1);
      D = S.years[y];
      if (!D) {
        if (del) return;
        D = S.years[y] = yEmpty();
      }
    }
    const t = k[0];
    const r = k.slice(2);
    const up = function (arr, id) {
      const j = arr.findIndex(function (x) { return x.id === id; });
      if (del) { if (j >= 0) arr.splice(j, 1); }
      else if (j >= 0) arr[j] = val;
      else arr.push(val);
    };

    if (t === 'c') up(D.courses, r);
    else if (t === 's') up(D.students, r);
    else if (t === 'a') up(D.activities, r);
    else if (t === 'r') up(D.recoveries, r);
    else if (t === 'h') up(D.sched, r);
    else if (t === 'n') up(D.plan, r);
    else if (t === 'o') up(D.obs, r);
    else if (t === 'l') { up(S.labs, r); if (!del && labFix) labFix(val); }
    else if (t === 'k') {
      const q = r.split('|');
      D.categories[q[0]] = D.categories[q[0]] || [];
      up(D.categories[q[0]], q[1]);
    } else if (t === 'g') { if (del) delete D.grades[r]; else D.grades[r] = val; }
    else if (t === 'm') { if (del) delete D.missing[r]; else D.missing[r] = val; }
    else if (t === 'b') { if (del) delete D.absent[r]; else D.absent[r] = val; }
    else if (t === 'x') { if (del) delete D.exempt[r]; else D.exempt[r] = val; }
    else if (t === 't') {
      const q = r.split('|');
      if (del) {
        const d = D.att[q[0]] && D.att[q[0]][q[1]];
        if (d) delete d[q[2]];
      } else {
        D.att[q[0]] = D.att[q[0]] || {};
        D.att[q[0]][q[1]] = D.att[q[0]][q[1]] || {};
        D.att[q[0]][q[1]][q[2]] = val;
      }
    } else if (t === 'y') { if (del) delete D.layouts[r]; else D.layouts[r] = val; }
    else if (t === 'u') { if (del) delete D.groups[r]; else D.groups[r] = val; }
    else if (t === 'p') { if (del) delete S.templates[r]; else S.templates[r] = val; }
    else if (t === 'z') { if (!del) S.settings[r] = val; }
  }

  function upgradeV1(doc, S) {
    if (!doc || !doc.items || (doc.v || 1) >= 2) return doc;
    const ly = Object.keys(S.years || {}).sort()[0] || String(new Date().getFullYear());
    const YT = 'csakgmrty';
    const items = {};
    Object.keys(doc.items).forEach(function (k) {
      items[(k[1] === ':' && YT.indexOf(k[0]) >= 0) ? (ly + '§' + k) : k] = doc.items[k];
    });
    items['Y:' + ly] = [doc.at || Date.now(), 1];
    return Object.assign({}, doc, { v: 2, items: items });
  }

  // Formato de entrada en sm.m[k]: [hash, ts, del(0|1), syncedTs(opcional)]
  function diffLocal(S, sm, baseTs, nowMs) {
    const F = flattenState(S);
    const m = sm.m;
    const ts = baseTs != null ? baseTs : hlcNow(sm, nowMs);
    let changed = 0;

    for (const k in F) {
      const h = hsh(F[k]);
      const e = m[k];
      if (!e || e[2] || e[0] !== h) {
        const prevSynced = e && e[3] != null ? e[3] : 0;
        m[k] = [h, ts, 0, prevSynced];
        changed++;
      }
    }
    const delTs = baseTs != null ? baseTs : hlcNow(sm, nowMs);
    for (const k in m) {
      if (!(k in F) && !m[k][2]) {
        const prevSynced = m[k][3] != null ? m[k][3] : 0;
        m[k] = [m[k][0], delTs, 1, prevSynced];
        changed++;
      }
    }
    if (changed > 0) sm.dirty = true;
    return changed;
  }

  function describeKey(key) {
    if (key.slice(0, 2) === 'Y:') return 'Año lectivo ' + key.slice(2);
    const i = key.indexOf('§');
    const yr = i > 0 ? key.slice(0, i) + ' · ' : '';
    const k = i > 0 ? key.slice(i + 1) : key;
    const t = k[0];
    const map = {
      c: 'Curso', s: 'Estudiante', k: 'Categoría', a: 'Actividad', g: 'Nota',
      m: 'No entregó', b: 'No presente', x: 'Exención', r: 'Nivelación',
      h: 'Horario', n: 'Planeación', o: 'Observador', t: 'Asistencia', y: 'Distribución', u: 'Grupos',
      l: 'Laboratorio', p: 'Plantilla', z: 'Ajuste'
    };
    return yr + (map[t] || 'Dato');
  }

  // Combina múltiples documentos remotos (por ejemplo si hubo archivos duplicados en Drive)
  function mergeRemoteDocs(docs, S) {
    const valid = (docs || []).filter(Boolean).map(function (d) { return upgradeV1(d, S); });
    if (!valid.length) return null;
    if (valid.length === 1) return valid[0];
    const merged = { v: 2, app: 'cuaderno-docente', at: 0, items: {} };
    valid.forEach(function (doc) {
      if ((doc.at || 0) > merged.at) merged.at = doc.at || 0;
      const items = doc.items || {};
      Object.keys(items).forEach(function (k) {
        const cur = merged.items[k];
        const cand = items[k];
        if (!cur || (cand[0] || 0) > (cur[0] || 0)) {
          merged.items[k] = cand;
        }
      });
    });
    return merged;
  }

  // Fusión determinista LWW + HLC con detección de conflictos concurrentes reales
  function computeMerge(S, sm, remoteDoc, nowMs) {
    const F = flattenState(S);
    const R = (remoteDoc && remoteDoc.items) || {};
    const m = sm.m;
    const adopt = {};
    const conflicts = [];
    let nAd = 0;
    let needUp = !remoteDoc;
    let maxTs = sm.hlc || 0;

    const allKeys = new Set(Object.keys(R).concat(Object.keys(m)));
    allKeys.forEach(function (k) {
      const r = R[k];
      const l = m[k];
      const rt = r ? (r[0] || 0) : -1;
      const lt = l ? (l[1] || 0) : -1;
      if (rt > maxTs) maxTs = rt;
      if (lt > maxTs) maxTs = lt;

      if (r && l) {
        const rDel = !!r[2];
        const lDel = !!l[2];
        const rHash = rDel ? '' : hsh(JSON.stringify(r[1]));
        const lHash = lDel ? '' : (l[0] || '');
        const same = (rDel === lDel) && (rDel || rHash === lHash);
        const syncedTs = l[3] || 0;
        const bothEdited = !same && syncedTs > 0 && lt > syncedTs && rt > syncedTs;

        if (same) {
          // Mismo contenido en ambos lados: alinear timestamp al mayor y marcar sincronizado
          const winTs = Math.max(rt, lt);
          l[1] = winTs;
          l[3] = winTs;
          if (lt > rt) needUp = true;
          return;
        }

        // Tie-breaker determinista si ambos timestamps coinciden exactamente
        const rDev = r[3] || '';
        const lDev = sm.devId || '';
        const remoteWins = rt > lt || (rt === lt && rDev > lDev);

        if (bothEdited) {
          conflicts.push({
            at: nowMs || Date.now(),
            key: k,
            label: describeKey(k),
            winner: remoteWins ? 'remote' : 'local',
            localVal: lDel ? null : (k in F ? JSON.parse(F[k]) : null),
            remoteVal: rDel ? null : r[1]
          });
        }

        if (remoteWins) {
          adopt[k] = r;
          nAd++;
        } else {
          needUp = true;
        }
      } else if (r && !l) {
        adopt[k] = r;
        nAd++;
      } else if (l && !r) {
        needUp = true;
      }
    });

    if (maxTs > (sm.hlc || 0)) sm.hlc = maxTs;
    return { adopt: adopt, nAd: nAd, needUp: needUp, conflicts: conflicts };
  }

  function buildPayload(S, sm, nowMs) {
    const F = flattenState(S);
    const m = sm.m;
    const cut = (nowMs || Date.now()) - TOMBSTONE_DAYS * 864e5;
    const items = {};
    Object.keys(m).forEach(function (k) {
      const e = m[k];
      if (e[2] && e[1] < cut) {
        delete m[k];
        return;
      }
      if (e[2]) {
        items[k] = [e[1], null, 1, sm.devId];
      } else if (k in F) {
        items[k] = [e[1], JSON.parse(F[k]), 0, sm.devId];
      }
    });
    return {
      v: 2,
      app: 'cuaderno-docente',
      at: nowMs || Date.now(),
      devId: sm.devId,
      items: items
    };
  }

  function pushLog(sm, entry) {
    sm.log = Array.isArray(sm.log) ? sm.log : [];
    sm.log.unshift(Object.assign({ at: Date.now() }, entry));
    if (sm.log.length > MAX_LOG) sm.log.length = MAX_LOG;
  }

  // Capa de operaciones Google Drive con control de concurrencia y deduplicación
  function createDriveClient(httpFn, httpErrFn) {
    const META_FIELDS = 'id,name,modifiedTime,version,headRevisionId,md5Checksum,trashed,parents';

    async function getMeta(tk, id) {
      const r = await httpFn('GET', DR_URL + '/' + encodeURIComponent(id) + '?fields=' + encodeURIComponent(META_FIELDS), {
        headers: { Authorization: 'Bearer ' + tk }
      });
      if (r.status === 404) return { notFound: true, headers: r.headers };
      if (r.status !== 200) throw httpErrFn(r, 'No se pudo consultar Drive');
      if (r.data && r.data.trashed) return { notFound: true, headers: r.headers };
      return { meta: r.data, headers: r.headers };
    }

    async function findAll(tk, fileName) {
      const q = "name='" + String(fileName).replace(/'/g, "\\'") + "' and trashed=false";
      const r = await httpFn('GET', DR_URL + '?q=' + encodeURIComponent(q) + '&fields=' + encodeURIComponent('files(' + META_FIELDS + ')') + '&orderBy=modifiedTime%20desc&pageSize=10', {
        headers: { Authorization: 'Bearer ' + tk }
      });
      if (r.status !== 200) throw httpErrFn(r, 'No se pudo buscar en Drive');
      return { files: (r.data && r.data.files) || [], headers: r.headers };
    }

    async function ensureFolder(tk) {
      const q = "name='" + FOLDER_NAME + "' and mimeType='" + FOLDER_MIME + "' and trashed=false";
      const r = await httpFn('GET', DR_URL + '?q=' + encodeURIComponent(q) + '&fields=files(id)&pageSize=1', {
        headers: { Authorization: 'Bearer ' + tk }
      });
      if (r.status === 200 && r.data && r.data.files && r.data.files[0]) {
        return r.data.files[0].id;
      }
      const c = await httpFn('POST', DR_URL + '?fields=id', {
        headers: { Authorization: 'Bearer ' + tk },
        json: { name: FOLDER_NAME, mimeType: FOLDER_MIME }
      });
      return c.status === 200 && c.data ? c.data.id : null;
    }

    async function read(tk, id) {
      const r = await httpFn('GET', DR_URL + '/' + encodeURIComponent(id) + '?alt=media', {
        headers: { Authorization: 'Bearer ' + tk }
      });
      if (r.status !== 200) throw httpErrFn(r, 'No se pudo leer el archivo de Drive');
      let d = r.data;
      if (typeof d === 'string') {
        try { d = JSON.parse(d); }
        catch (e) { throw new Error('El archivo de sincronización en Drive está dañado'); }
      }
      return { doc: d, headers: r.headers };
    }

    async function write(tk, id, fileName, doc) {
      const HD = { Authorization: 'Bearer ' + tk };
      if (!id) {
        const folderId = await ensureFolder(tk).catch(function () { return null; });
        const meta = {
          name: fileName,
          mimeType: 'application/json',
          description: 'Datos de sincronización de la app Cuaderno del docente'
        };
        if (folderId) meta.parents = [folderId];
        const c = await httpFn('POST', DR_URL + '?fields=' + encodeURIComponent(META_FIELDS), {
          headers: HD,
          json: meta
        });
        if (c.status !== 200) throw httpErrFn(c, 'No se pudo crear el archivo en Drive');
        id = c.data.id;
      }
      const u = await httpFn('PATCH', UP_URL + '/' + encodeURIComponent(id) + '?uploadType=media&fields=' + encodeURIComponent(META_FIELDS), {
        headers: Object.assign({ 'Content-Type': 'application/json; charset=UTF-8' }, HD),
        body: JSON.stringify(doc)
      });
      if (u.status !== 200) throw httpErrFn(u, 'No se pudo subir a Drive');
      return { id: id, meta: u.data || { id: id }, headers: u.headers };
    }

    async function trash(tk, id) {
      try {
        await httpFn('PATCH', DR_URL + '/' + encodeURIComponent(id), {
          headers: { Authorization: 'Bearer ' + tk },
          json: { trashed: true }
        });
      } catch (e) {}
    }

    return { getMeta: getMeta, findAll: findAll, read: read, write: write, trash: trash };
  }

  // Orquestador completo de una sincronización con:
  // - pre-chequeo de metadatos (ahorra descargas cuando nada cambió)
  // - deduplicación automática de archivos duplicados
  // - control optimista de concurrencia (reintenta si otro dispositivo subió mientras fusionábamos)
  // - reloj lógico HLC y registro de conflictos
  async function runSync(ctx) {
    const S = ctx.state;
    const au = ctx.auth;
    const sm = defaultMeta(ctx.meta);
    const drive = ctx.drive;
    const fileName = ctx.fileName;
    const opt = ctx.opt || {};
    const helpers = ctx.helpers;
    const now = ctx.now || function () { return Date.now(); };

    const tk = await ctx.getToken();
    const first = !sm.init;

    // Actualiza el diff local primero para saber con certeza si hay cambios pendientes
    if (!first) diffLocal(S, sm, null, now());

    // 1. Pre-chequeo rápido: si ya tenemos fid, no es primera sync, no hay cambios locales y no se forzó descarga
    if (!first && au.fid && !sm.dirty && !opt.force) {
      const check = await drive.getMeta(tk, au.fid);
      if (check.headers && check.headers.date) updateClockSkew(sm, check.headers.date, now());
      if (check.notFound) {
        au.fid = '';
        sm.remoteRev = '';
        sm.remoteMod = '';
      } else if (check.meta) {
        const rev = check.meta.headRevisionId || check.meta.version || check.meta.modifiedTime || '';
        if (rev && sm.remoteRev && rev === sm.remoteRev) {
          sm.last = now();
          pushLog(sm, { kind: 'noop', msg: 'Sin cambios (verificación rápida)' });
          return { status: 'noop', adopted: 0, uploaded: false, conflicts: [], meta: sm };
        }
      }
    }

    // 2. Bucle con control optimista de concurrencia (hasta 3 intentos si otro equipo subió a mitad del proceso)
    for (let attempt = 0; attempt < 3; attempt++) {
      let fid = au.fid || '';
      let remoteMeta = null;
      let duplicateIds = [];
      let remoteDocs = [];

      if (fid) {
        const info = await drive.getMeta(tk, fid);
        if (info.headers && info.headers.date) updateClockSkew(sm, info.headers.date, now());
        if (info.notFound) {
          fid = '';
        } else {
          remoteMeta = info.meta;
          const rd = await drive.read(tk, fid);
          if (rd.headers && rd.headers.date) updateClockSkew(sm, rd.headers.date, now());
          remoteDocs.push(rd.doc);
        }
      }

      if (!fid) {
        const found = await drive.findAll(tk, fileName);
        if (found.headers && found.headers.date) updateClockSkew(sm, found.headers.date, now());
        if (found.files.length) {
          remoteMeta = found.files[0];
          fid = remoteMeta.id;
          for (let i = 0; i < found.files.length; i++) {
            const f = found.files[i];
            try {
              const rd = await drive.read(tk, f.id);
              if (rd.headers && rd.headers.date) updateClockSkew(sm, rd.headers.date, now());
              remoteDocs.push(rd.doc);
              if (i > 0) duplicateIds.push(f.id);
            } catch (e) {
              if (i === 0) throw e;
            }
          }
        }
      }

      const legacy = remoteDocs.some(function (d) { return d && (d.v || 1) < 2; });
      const remote = mergeRemoteDocs(remoteDocs, S);

      // Primera sincronización con datos ya existentes en Drive: pedir confirmación al usuario
      if (first && remote && !opt.confirmed && !sm.upg) {
        return { status: 'confirm', meta: sm };
      }

      if (first) {
        if (helpers.takeSnap) helpers.takeSnap('Antes de sincronizar');
        diffLocal(S, sm, remote ? 0 : hlcNow(sm, now()), now());
      } else {
        diffLocal(S, sm, null, now());
      }

      const res = computeMerge(S, sm, remote, now());
      const hadDups = duplicateIds.length > 0;

      // Aplicar cambios adoptados desde Drive
      Object.keys(res.adopt).forEach(function (k) {
        const r = res.adopt[k];
        applyItem(S, k, r[2] ? null : r[1], !!r[2], helpers);
      });

      if (res.nAd > 0) {
        const F2 = flattenState(S);
        Object.keys(res.adopt).forEach(function (k) {
          const r = res.adopt[k];
          sm.m[k] = (r[2] || !(k in F2))
            ? ['', r[0], 1, r[0]]
            : [hsh(F2[k]), r[0], 0, r[0]];
        });
        if (helpers.afterAdopt) helpers.afterAdopt();
      }

      // Registrar conflictos detectados
      if (res.conflicts.length) {
        sm.conflicts = res.conflicts.concat(sm.conflicts || []).slice(0, MAX_CONFLICTS);
      }

      let uploaded = false;
      const shouldWrite = res.needUp || legacy || hadDups;
      const beforeRev = remoteMeta ? (remoteMeta.headRevisionId || remoteMeta.version || remoteMeta.modifiedTime || '') : '';

      if (shouldWrite) {
        // Control de concurrencia: antes de sobreescribir un archivo existente, verificar que no cambió en Drive
        if (fid && beforeRev) {
          const pre = await drive.getMeta(tk, fid);
          if (pre.headers && pre.headers.date) updateClockSkew(sm, pre.headers.date, now());
          const curRev = pre.meta ? (pre.meta.headRevisionId || pre.meta.version || pre.meta.modifiedTime || '') : '';
          if (curRev && curRev !== beforeRev && attempt < 2) {
            // Otro dispositivo subió mientras fusionábamos: re-descargar y re-fusionar para no perder nada
            au.fid = fid;
            pushLog(sm, { kind: 'retry', msg: 'Drive cambió durante la fusión; reintentando sin sobreescribir' });
            continue;
          }
        }

        const payload = buildPayload(S, sm, now());
        const wr = await drive.write(tk, fid, fileName, payload);
        if (wr.headers && wr.headers.date) updateClockSkew(sm, wr.headers.date, now());
        fid = wr.id;
        remoteMeta = wr.meta || remoteMeta;
        uploaded = true;

        // Marcar todos los ítems locales como sincronizados a su timestamp actual
        Object.keys(sm.m).forEach(function (k) {
          sm.m[k][3] = sm.m[k][1];
        });

        // Limpiar archivos duplicados ya fusionados
        for (let i = 0; i < duplicateIds.length; i++) {
          await drive.trash(tk, duplicateIds[i]);
        }
      } else {
        // Alinear syncedTs cuando no hubo subida
        Object.keys(sm.m).forEach(function (k) {
          if (!sm.m[k][3] || sm.m[k][3] < sm.m[k][1]) sm.m[k][3] = sm.m[k][1];
        });
      }

      au.fid = fid;
      sm.init = 1;
      sm.upg = 0;
      sm.dirty = false;
      sm.last = now();
      sm.remoteRev = remoteMeta ? (remoteMeta.headRevisionId || remoteMeta.version || remoteMeta.modifiedTime || '') : '';
      sm.remoteMod = remoteMeta ? (remoteMeta.modifiedTime || '') : '';

      pushLog(sm, {
        kind: 'ok',
        adopted: res.nAd,
        uploaded: uploaded,
        conflicts: res.conflicts.length,
        dedup: duplicateIds.length,
        msg: (res.nAd ? 'Recibidos ' + res.nAd : 'Sin cambios entrantes') +
          (uploaded ? ' · Subido a Drive' : '') +
          (res.conflicts.length ? ' · ' + res.conflicts.length + ' conflicto(s)' : '') +
          (duplicateIds.length ? ' · ' + duplicateIds.length + ' duplicado(s) unificado(s)' : '')
      });

      return {
        status: 'ok',
        adopted: res.nAd,
        uploaded: uploaded,
        conflicts: res.conflicts,
        dedup: duplicateIds.length,
        meta: sm
      };
    }

    throw new Error('No se pudo completar la sincronización por cambios simultáneos; intenta de nuevo.');
  }

  const api = {
    SYNC_SCOPE: SYNC_SCOPE,
    SSET: SSET,
    genId: genId,
    hsh: hsh,
    cleanSyncTag: cleanSyncTag,
    syncFileName: syncFileName,
    pkcePair: pkcePair,
    buildAuthUrl: buildAuthUrl,
    encodeConfig: encodeConfig,
    decodeConfig: decodeConfig,
    defaultMeta: defaultMeta,
    hlcNow: hlcNow,
    updateClockSkew: updateClockSkew,
    flattenState: flattenState,
    applyItem: applyItem,
    upgradeV1: upgradeV1,
    diffLocal: diffLocal,
    describeKey: describeKey,
    mergeRemoteDocs: mergeRemoteDocs,
    computeMerge: computeMerge,
    buildPayload: buildPayload,
    pushLog: pushLog,
    createDriveClient: createDriveClient,
    runSync: runSync
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.SyncCore = api;
})(typeof globalThis !== 'undefined' ? globalThis : window);
