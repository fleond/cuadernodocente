/* Almacenamiento local con IndexedDB (sin límite de 5 MB de localStorage)
 * Mantiene caché en memoria para lecturas síncronas y migración transparente desde localStorage. */
(function (root) {
  'use strict';

  const DB_NAME = 'CuadernoDocenteDB';
  const STORE = 'kv';
  const DB_VER = 1;

  let db = null;
  let ready = false;
  let backend = 'localstorage';
  const cache = new Map();
  let writeChain = Promise.resolve();

  function lsRead(k) {
    try { return localStorage.getItem(k); } catch (e) { return null; }
  }
  function lsWrite(k, v) {
    try { localStorage.setItem(k, v); return true; } catch (e) { return false; }
  }
  function lsDel(k) {
    try { localStorage.removeItem(k); } catch (e) {}
  }

  function openDb() {
    return new Promise(function (resolve, reject) {
      if (typeof indexedDB === 'undefined') return reject(new Error('IndexedDB no disponible'));
      let req;
      try { req = indexedDB.open(DB_NAME, DB_VER); } catch (e) { return reject(e); }
      req.onupgradeneeded = function () {
        const d = req.result;
        if (!d.objectStoreNames.contains(STORE)) d.createObjectStore(STORE);
      };
      req.onsuccess = function () { resolve(req.result); };
      req.onerror = function () { reject(req.error || new Error('Error abriendo IndexedDB')); };
    });
  }

  function idbGetAll(d) {
    return new Promise(function (resolve, reject) {
      try {
        const tx = d.transaction(STORE, 'readonly');
        const st = tx.objectStore(STORE);
        const out = new Map();
        const cur = st.openCursor();
        cur.onsuccess = function () {
          const c = cur.result;
          if (c) { out.set(String(c.key), c.value); c.continue(); }
          else resolve(out);
        };
        cur.onerror = function () { reject(cur.error); };
      } catch (e) { reject(e); }
    });
  }

  function idbOp(fn) {
    if (!db) return Promise.resolve();
    writeChain = writeChain.then(function () {
      return new Promise(function (resolve) {
        try {
          const tx = db.transaction(STORE, 'readwrite');
          fn(tx.objectStore(STORE));
          tx.oncomplete = function () { resolve(); };
          tx.onerror = function () { resolve(); };
          tx.onabort = function () { resolve(); };
        } catch (e) { resolve(); }
      });
    });
    return writeChain;
  }

  function shouldMirrorLs(k, v) {
    // Mantiene espejo en localStorage solo para claves pequeñas (perfiles/auth/estado chico)
    // Nunca duplica snapshots grandes para no agotar la cuota de 5 MB.
    if (k.indexOf('_snaps_') >= 0) return false;
    return typeof v === 'string' && v.length < 300000;
  }

  async function init(migrateKeys) {
    if (ready) return { backend: backend, migrated: 0 };
    let migrated = 0;
    try {
      db = await openDb();
      const all = await idbGetAll(db);
      all.forEach(function (v, k) { cache.set(k, v); });
      backend = 'indexeddb';

      // Migra automáticamente claves existentes en localStorage que aún no estén en IndexedDB
      const keys = new Set(Array.isArray(migrateKeys) ? migrateKeys : []);
      try {
        for (let i = 0; i < localStorage.length; i++) {
          const lk = localStorage.key(i);
          if (lk && lk.indexOf('cuaderno_docente_') === 0) keys.add(lk);
        }
      } catch (e) {}

      const toMigrate = [];
      keys.forEach(function (k) {
        if (!cache.has(k)) {
          const raw = lsRead(k);
          if (raw != null) {
            cache.set(k, raw);
            toMigrate.push([k, raw]);
          }
        }
      });

      if (toMigrate.length) {
        await idbOp(function (st) {
          toMigrate.forEach(function (pair) { st.put(pair[1], pair[0]); });
        });
        migrated = toMigrate.length;
      }
    } catch (e) {
      db = null;
      backend = 'localstorage';
    }
    ready = true;
    return { backend: backend, migrated: migrated };
  }

  function get(k) {
    if (cache.has(k)) return cache.get(k);
    const raw = lsRead(k);
    if (raw != null) cache.set(k, raw);
    return raw;
  }

  function set(k, v) {
    const s = String(v);
    cache.set(k, s);
    if (db) {
      idbOp(function (st) { st.put(s, k); });
      if (shouldMirrorLs(k, s)) lsWrite(k, s);
      else if (k.indexOf('_snaps_') >= 0) lsDel(k); // Libera espacio en localStorage si migró a IndexedDB
      return true;
    }
    return lsWrite(k, s);
  }

  function del(k) {
    cache.delete(k);
    if (db) idbOp(function (st) { st.delete(k); });
    lsDel(k);
  }

  function flush() { return writeChain; }

  async function stats() {
    let bytes = 0;
    cache.forEach(function (v, k) {
      if (typeof v === 'string') bytes += v.length * 2;
    });
    let quota = null, usage = null;
    try {
      if (typeof navigator !== 'undefined' && navigator.storage && navigator.storage.estimate) {
        const est = await navigator.storage.estimate();
        quota = est.quota || null;
        usage = est.usage || null;
      }
    } catch (e) {}
    return { backend: backend, keys: cache.size, bytes: bytes, quota: quota, usage: usage };
  }

  const api = {
    init: init,
    get: get,
    set: set,
    del: del,
    flush: flush,
    stats: stats,
    backend: function () { return backend; },
    isReady: function () { return ready; }
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.IDBStore = api;
})(typeof globalThis !== 'undefined' ? globalThis : window);
