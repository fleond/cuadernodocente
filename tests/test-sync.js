// Pruebas automatizadas del motor de sincronización (www/sync-core.js)
// Ejecución: node tests/test-sync.js
'use strict';

const assert = require('assert');
const crypto = require('crypto');
const SyncCore = require('../www/sync-core.js');

function yEmpty() {
  return {
    courses: [], students: [], categories: {}, activities: [], grades: {},
    recoveries: [], att: {}, missing: {}, absent: {}, exempt: {},
    avisos: [], layouts: {}, groups: {}, sched: [], plan: [], obs: []
  };
}

function makeState() {
  return {
    v: 2,
    year: '2026',
    years: { '2026': yEmpty() },
    labs: [{ id: 'labA', name: 'Lab A', mesas: 4, puestos: 6, sillas: [6, 6, 6, 6] }],
    templates: {},
    ui: {},
    settings: { docente: 'Ana', pass: 3, pdfObs: 'Buen desempeño' }
  };
}

function createMockDrive(serverNowMs) {
  const files = new Map(); // id -> { meta, doc, trashed }
  let seq = 1;
  let reads = 0;
  let writes = 0;
  let trashes = 0;
  let onBeforeSecondMeta = null;
  const hdr = () => ({ date: new Date(serverNowMs || 1798000000000).toUTCString() });

  function putFile(id, name, doc, rev) {
    const meta = {
      id: id,
      name: name,
      modifiedTime: new Date(1798000000000 + seq * 1000).toISOString(),
      version: String(seq),
      headRevisionId: rev || ('rev-' + seq),
      trashed: false
    };
    seq++;
    files.set(id, { meta: meta, doc: JSON.parse(JSON.stringify(doc)), trashed: false });
    return meta;
  }

  let metaCalls = 0;
  const client = {
    async getMeta(_tk, id) {
      metaCalls++;
      if (onBeforeSecondMeta && metaCalls === 2) {
        const fn = onBeforeSecondMeta;
        onBeforeSecondMeta = null;
        fn();
      }
      const f = files.get(id);
      if (!f || f.trashed) return { notFound: true, headers: hdr() };
      return { meta: Object.assign({}, f.meta), headers: hdr() };
    },
    async findAll(_tk, name) {
      const list = [];
      files.forEach(f => {
        if (!f.trashed && f.meta.name === name) list.push(Object.assign({}, f.meta));
      });
      list.sort((a, b) => (b.modifiedTime > a.modifiedTime ? 1 : -1));
      return { files: list, headers: hdr() };
    },
    async read(_tk, id) {
      reads++;
      const f = files.get(id);
      if (!f || f.trashed) throw Object.assign(new Error('404'), { status: 404 });
      return { doc: JSON.parse(JSON.stringify(f.doc)), headers: hdr() };
    },
    async write(_tk, id, name, doc) {
      writes++;
      const fid = id || ('file-' + seq);
      const meta = putFile(fid, name, doc);
      return { id: fid, meta: meta, headers: hdr() };
    },
    async trash(_tk, id) {
      trashes++;
      const f = files.get(id);
      if (f) { f.trashed = true; f.meta.trashed = true; }
    }
  };

  return {
    client,
    files,
    putFile,
    setOnBeforeSecondMeta(fn) { metaCalls = 0; onBeforeSecondMeta = fn; },
    counts() { return { reads, writes, trashes }; },
    resetCounts() { reads = 0; writes = 0; trashes = 0; }
  };
}

async function run() {
  // 1. PKCE S256
  const pk = await SyncCore.pkcePair();
  assert.strictEqual(pk.method, 'S256');
  assert.ok(pk.verifier.length >= 43, 'verifier debe tener >= 43 chars');
  const expected = crypto.createHash('sha256').update(pk.verifier).digest('base64')
    .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  assert.strictEqual(pk.challenge, expected, 'PKCE S256 challenge debe coincidir con SHA-256');

  // 2. Código de transferencia de configuración + nombres de perfil
  const code = SyncCore.encodeConfig({ cid: '123.apps.googleusercontent.com', sec: 'secreto', mode: 'pkce', tag: 'Laura Gómez' });
  assert.ok(code.startsWith('CD-SYNC:'));
  const dec = SyncCore.decodeConfig(code);
  assert.strictEqual(dec.cid, '123.apps.googleusercontent.com');
  assert.strictEqual(dec.sec, 'secreto');
  assert.strictEqual(dec.mode, 'pkce');
  assert.strictEqual(dec.tag, 'laura-gomez');
  assert.strictEqual(SyncCore.syncFileName('main', ''), 'Cuaderno del docente - sincronización.json');
  assert.strictEqual(SyncCore.syncFileName('u123', 'Laura Gómez'), SyncCore.syncFileName('u999', 'laura-gomez'));

  // 3. Flatten / Apply round-trip incluyendo pdfObs y múltiples años
  const s1 = makeState();
  s1.years['2026'].courses.push({ id: 'c1', name: '10-A', subject: 'Química' });
  s1.years['2026'].students.push({ id: 's1', courseId: 'c1', name: 'Ana María' });
  s1.years['2026'].grades['a1|s1'] = 4.5;
  s1.years['2026'].att['c1'] = { '2026-03-10': { s1: { s: 'P', uni: false } } };
  s1.years['2026'].obs.push({ id: 'o1', cid: 'c1', sid: 's1', date: '2026-03-10', ts: 1000, type: 'pos', cat: 'part', note: 'Gran aporte', act: '', ack: false });
  s1.years['2026'].groups['c1'] = { ts: 2000, mode: 'size', strat: 'bal', teams: [['s1']] };
  const flat = SyncCore.flattenState(s1);
  assert.ok('z:pdfObs' in flat, 'pdfObs debe sincronizarse');
  assert.ok('2026§o:o1' in flat, 'obs debe sincronizarse');
  assert.ok('2026§u:c1' in flat, 'groups debe sincronizarse');
  assert.strictEqual(SyncCore.describeKey('2026§o:o1'), '2026 · Observador');
  assert.strictEqual(SyncCore.describeKey('2026§u:c1'), '2026 · Grupos');
  const s2 = makeState();
  s2.settings.pdfObs = '';
  Object.keys(flat).forEach(k => SyncCore.applyItem(s2, k, JSON.parse(flat[k]), false, { yEmpty }));
  assert.strictEqual(s2.years['2026'].grades['a1|s1'], 4.5);
  assert.strictEqual(s2.settings.pdfObs, 'Buen desempeño');
  assert.strictEqual(s2.years['2026'].obs.length, 1);
  assert.strictEqual(s2.years['2026'].obs[0].note, 'Gran aporte');
  assert.deepStrictEqual(s2.years['2026'].groups['c1'].teams, [['s1']]);

  // 4. Actualización legacy v1 -> v2
  const v1 = { v: 1, at: 1000, items: { 'c:c1': [1000, { id: 'c1', name: '9-A' }] } };
  const v2 = SyncCore.upgradeV1(v1, makeState());
  assert.strictEqual(v2.v, 2);
  assert.ok('2026§c:c1' in v2.items);
  assert.ok('Y:2026' in v2.items);

  // 5. Protección contra desfase de reloj (HLC) + verificación rápida noop
  const drive = createMockDrive();
  const stateA = makeState();
  stateA.years['2026'].grades['a1|s1'] = 4.0;
  const authA = { fid: '' };
  let metaA = SyncCore.defaultMeta(null);
  const fileName = SyncCore.syncFileName('main', '');
  const nowReal = 1798000000000;

  let res = await SyncCore.runSync({
    state: stateA, auth: authA, meta: metaA, drive: drive.client, fileName,
    getToken: async () => 'tk', helpers: { yEmpty }, now: () => nowReal
  });
  assert.strictEqual(res.status, 'ok');
  assert.strictEqual(res.uploaded, true);
  metaA = res.meta;

  // Verificación rápida sin cambios: 0 descargas, 0 subidas
  drive.resetCounts();
  res = await SyncCore.runSync({
    state: stateA, auth: authA, meta: metaA, drive: drive.client, fileName,
    getToken: async () => 'tk', helpers: { yEmpty }, now: () => nowReal + 5000
  });
  assert.strictEqual(res.status, 'noop');
  assert.strictEqual(drive.counts().reads, 0, 'noop no debe descargar el JSON');
  assert.strictEqual(drive.counts().writes, 0, 'noop no debe subir');

  // Dispositivo B con reloj 1 hora ATRASADO sincroniza, luego edita la nota -> HLC garantiza que su edición gana
  const stateB = makeState();
  const authB = { fid: '' };
  let metaB = SyncCore.defaultMeta(null);
  const clockB = () => nowReal - 3600000; // 1 hora atrás
  res = await SyncCore.runSync({
    state: stateB, auth: authB, meta: metaB, drive: drive.client, fileName,
    opt: { confirmed: true }, getToken: async () => 'tk', helpers: { yEmpty }, now: clockB
  });
  assert.strictEqual(stateB.years['2026'].grades['a1|s1'], 4.0);
  metaB = res.meta;

  // B cambia la nota a 4.8 con su reloj atrasado; HLC sube el timestamp por encima del remoto
  stateB.years['2026'].grades['a1|s1'] = 4.8;
  SyncCore.diffLocal(stateB, metaB, null, clockB());
  res = await SyncCore.runSync({
    state: stateB, auth: authB, meta: metaB, drive: drive.client, fileName,
    getToken: async () => 'tk', helpers: { yEmpty }, now: clockB
  });
  assert.strictEqual(res.uploaded, true);
  assert.strictEqual(drive.files.get(authB.fid).doc.items['2026§g:a1|s1'][1], 4.8);

  // 6. Detección de conflicto concurrente real (A y B editan la misma nota sin sincronizar)
  stateA.years['2026'].grades['a1|s1'] = 3.2;
  SyncCore.diffLocal(stateA, metaA, null, nowReal + 10000);
  res = await SyncCore.runSync({
    state: stateA, auth: authA, meta: metaA, drive: drive.client, fileName,
    getToken: async () => 'tk', helpers: { yEmpty }, now: () => nowReal + 10000
  });
  assert.strictEqual(res.conflicts.length, 1, 'Debe detectar 1 conflicto concurrente');
  assert.ok(res.meta.conflicts.length >= 1, 'Debe guardar el conflicto en el registro');
  metaA = res.meta;

  // 7. Control optimista de concurrencia: Drive cambia ENTRE read() y write() -> reintenta sin perder datos
  stateA.years['2026'].grades['a1|s2'] = 5.0;
  SyncCore.diffLocal(stateA, metaA, null, nowReal + 20000);
  drive.setOnBeforeSecondMeta(() => {
    // Simula que otro dispositivo subió s3 mientras A estaba fusionando
    const cur = drive.files.get(authA.fid).doc;
    cur.items['2026§g:a1|s3'] = [nowReal + 15000, 4.9, 0, 'd_other'];
    drive.putFile(authA.fid, fileName, cur, 'rev-concurrent');
  });
  res = await SyncCore.runSync({
    state: stateA, auth: authA, meta: metaA, drive: drive.client, fileName,
    getToken: async () => 'tk', helpers: { yEmpty }, now: () => nowReal + 20000
  });
  assert.strictEqual(res.status, 'ok');
  assert.strictEqual(stateA.years['2026'].grades['a1|s2'], 5.0, 'Se conserva el cambio local de A');
  assert.strictEqual(stateA.years['2026'].grades['a1|s3'], 4.9, 'No se pierde el cambio concurrente de otro equipo');
  const finalItems = drive.files.get(authA.fid).doc.items;
  assert.strictEqual(finalItems['2026§g:a1|s2'][1], 5.0);
  assert.strictEqual(finalItems['2026§g:a1|s3'][1], 4.9);

  // 8. Deduplicación automática si existen 2 archivos con el mismo nombre en Drive
  const driveDup = createMockDrive();
  driveDup.putFile('f1', fileName, { v: 2, at: 1000, items: { '2026§g:a1|s1': [1000, 4.1] } });
  driveDup.putFile('f2', fileName, { v: 2, at: 2000, items: { '2026§g:a1|s2': [2000, 3.9] } });
  const stateDup = makeState();
  const authDup = { fid: '' };
  const resDup = await SyncCore.runSync({
    state: stateDup, auth: authDup, meta: SyncCore.defaultMeta(null), drive: driveDup.client, fileName,
    opt: { confirmed: true }, getToken: async () => 'tk', helpers: { yEmpty }, now: () => nowReal
  });
  assert.strictEqual(resDup.dedup, 1, 'Debe detectar y limpiar 1 archivo duplicado');
  assert.strictEqual(stateDup.years['2026'].grades['a1|s1'], 4.1);
  assert.strictEqual(stateDup.years['2026'].grades['a1|s2'], 3.9);
  assert.strictEqual(driveDup.counts().trashes, 1, 'Debe enviar el duplicado a la papelera');

  // 9. Validación de sintaxis del bloque <script> principal en www/index.html
  const fs = require('fs');
  const path = require('path');
  const html = fs.readFileSync(path.join(__dirname, '..', 'www', 'index.html'), 'utf8');
  const m = html.match(/<script>\s*([\s\S]*?)<\/script>/);
  assert.ok(m && m[1].length > 1000, 'No se encontró el script principal de www/index.html');
  new Function(m[1]);

  console.log('Pruebas de SyncCore y sintaxis de index.html OK (9/9 suites)');
}

run().catch(e => {
  console.error('FALLO EN PRUEBAS SYNC:', e);
  process.exit(1);
});
