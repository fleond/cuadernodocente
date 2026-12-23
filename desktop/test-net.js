// Prueba del puente de red y del servidor loopback OAuth PKCE (sin salir a internet).
const http = require('http');
const { netRequest } = require('./net');
const { startLoopbackAuth, cancelLoopbackAuth } = require('./oauth');

(async () => {
  const srv = http.createServer((req, res) => {
    if (req.url === '/slow') return; // nunca responde (para probar timeout)
    let b = '';
    req.on('data', d => b += d);
    req.on('end', () => {
      res.setHeader('Content-Type', 'application/json');
      res.setHeader('Date', new Date().toUTCString());
      res.end(JSON.stringify({ m: req.method, ct: req.headers['content-type'] || '', b }));
    });
  });
  await new Promise(r => srv.listen(0, '127.0.0.1', r));
  const port = srv.address().port;

  // 1. Dominios ajenos bloqueados
  const bad = await netRequest('GET', 'https://evil.example.com/x', {}, {});
  if (bad.status !== 0) throw new Error('debió bloquear dominios ajenos');

  // 2. Pruebas de form, json, get y headers.date
  const real = global.fetch;
  global.fetch = (u, init) => {
    const path = String(u).includes('/slow') ? '/slow' : '/';
    return real('http://127.0.0.1:' + port + path, init);
  };
  const a = await netRequest('POST', 'https://oauth2.googleapis.com/token', { 'Content-Type': 'application/x-www-form-urlencoded' }, { form: { a: '1', b: 'x y' } });
  if (a.status !== 200 || a.data.m !== 'POST' || a.data.b !== 'a=1&b=x+y' || !a.headers.date) throw new Error('form/date mal: ' + JSON.stringify(a));
  const b = await netRequest('POST', 'https://www.googleapis.com/upload/x', { 'Content-Type': 'application/json' }, { json: { k: 2 } });
  if (b.data.b !== '{"k":2}') throw new Error('json mal');
  const c = await netRequest('GET', 'https://www.googleapis.com/drive/v3/files', {}, {});
  if (c.data.m !== 'GET' || c.data.b !== '') throw new Error('get mal');

  // 3. Timeout real en netRequest
  const slow = await netRequest('GET', 'https://www.googleapis.com/drive/v3/slow', {}, { timeoutMs: 2000 });
  if (slow.status !== 0 || !/timeout/i.test(String(slow.data))) throw new Error('timeout mal: ' + JSON.stringify(slow));

  // 4. Loopback OAuth PKCE completo
  global.fetch = real;
  const authPromise = startLoopbackAuth(
    { clientId: 'test-cid', challenge: 'chal123', state: 'st999' },
    (url, info) => {
      if (!url.includes('code_challenge=chal123') || !url.includes('code_challenge_method=S256')) {
        throw new Error('URL PKCE mal formada');
      }
      real(info.redirectUri + '?code=abc123&state=st999').catch(() => {});
    }
  );
  const authRes = await authPromise;
  if (authRes.code !== 'abc123' || authRes.state !== 'st999' || !authRes.redirectUri.startsWith('http://127.0.0.1:')) {
    throw new Error('oauth loopback mal: ' + JSON.stringify(authRes));
  }

  // 5. Cancelación limpia de OAuth loopback
  const cancelP = startLoopbackAuth({ clientId: 'test-cid', challenge: 'c', state: 's' }, () => {
    setTimeout(() => cancelLoopbackAuth(), 30);
  });
  let canceled = false;
  try { await cancelP; } catch (e) { canceled = /cancelad/i.test(e.message); }
  if (!canceled) throw new Error('oauth cancel mal');

  console.log('puente de red y OAuth PKCE OK');
  if (srv.closeAllConnections) srv.closeAllConnections();
  srv.close();
  process.exit(0);
})().catch(e => { console.error(e); process.exit(1); });
