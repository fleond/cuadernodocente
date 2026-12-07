// Prueba del puente de red con un servidor local que imita a Google (sin salir a internet).
const http = require('http');
const { netRequest } = require('./net');
(async () => {
  const srv = http.createServer((req, res) => { let b = ''; req.on('data', d => b += d); req.on('end', () => { res.setHeader('Content-Type', 'application/json'); res.end(JSON.stringify({ m: req.method, ct: req.headers['content-type'] || '', b })); }); });
  await new Promise(r => srv.listen(0, r));
  const port = srv.address().port;
  const bad = await netRequest('GET', 'https://evil.example.com/x', {}, {});
  if (bad.status !== 0) throw new Error('debió bloquear dominios ajenos');
  // el filtro solo admite Google; para probar el cuerpo se reemplaza fetch
  const real = global.fetch;
  global.fetch = (u, init) => real('http://127.0.0.1:' + port + '/', init);
  const a = await netRequest('POST', 'https://oauth2.googleapis.com/token', { 'Content-Type': 'application/x-www-form-urlencoded' }, { form: { a: '1', b: 'x y' } });
  if (a.status !== 200 || a.data.m !== 'POST' || a.data.b !== 'a=1&b=x+y') throw new Error('form mal: ' + JSON.stringify(a));
  const b = await netRequest('POST', 'https://www.googleapis.com/upload/x', { 'Content-Type': 'application/json' }, { json: { k: 2 } });
  if (b.data.b !== '{"k":2}') throw new Error('json mal');
  const c = await netRequest('GET', 'https://www.googleapis.com/drive/v3/files', {}, {});
  if (c.data.m !== 'GET' || c.data.b !== '') throw new Error('get mal');
  console.log('puente de red OK'); srv.close(); process.exit(0);
})().catch(e => { console.error(e); process.exit(1); });
