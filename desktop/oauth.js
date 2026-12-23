// Servidor loopback temporal (127.0.0.1) para OAuth 2.0 + PKCE en escritorio (RFC 8252).
const http = require('http');

let activeCancel = null;

function htmlPage(ok, title, msg) {
  const color = ok ? '#0B6B55' : '#A12A2A';
  return '<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>' + title + '</title></head>' +
    '<body style="font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:#F5F6F2;color:#17302A;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:24px;box-sizing:border-box">' +
    '<div style="background:#fff;border:1px solid #DDE3DE;border-radius:16px;padding:28px 24px;max-width:420px;text-align:center">' +
    '<h1 style="margin:0 0 10px;font-size:22px;color:' + color + '">' + title + '</h1>' +
    '<p style="margin:0;line-height:1.5;color:#4F625C">' + msg + '</p>' +
    '</div></body></html>';
}

function cancelLoopbackAuth() {
  if (activeCancel) {
    const fn = activeCancel;
    activeCancel = null;
    fn();
  }
}

function startLoopbackAuth(opts, openExternal, onDone) {
  cancelLoopbackAuth();
  opts = opts || {};
  const timeoutMs = Math.max(10000, Math.min(600000, Number(opts.timeoutMs) || 300000));

  return new Promise((resolve, reject) => {
    let settled = false;
    let timer = null;
    const srv = http.createServer((req, res) => {
      try {
        const u = new URL(req.url || '/', 'http://127.0.0.1');
        if (u.pathname !== '/callback') {
          res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
          res.end('Not found');
          return;
        }
        const code = u.searchParams.get('code') || '';
        const state = u.searchParams.get('state') || '';
        const err = u.searchParams.get('error') || '';

        if (err) {
          res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
          res.end(htmlPage(false, 'Autorización cancelada', 'Puedes cerrar esta pestaña y volver a Cuaderno del docente.'));
          finish(new Error(err === 'access_denied' ? 'Cancelaste la autorización en Google.' : 'Google respondió: ' + err));
          return;
        }
        if (!code || (opts.state && state !== opts.state)) {
          res.writeHead(400, { 'Content-Type': 'text/html; charset=utf-8' });
          res.end(htmlPage(false, 'Respuesta no válida', 'El estado de seguridad no coincide. Vuelve a intentarlo desde la app.'));
          finish(new Error('Respuesta de autorización no válida (state).'));
          return;
        }
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end(htmlPage(true, '¡Cuenta conectada!', 'Ya puedes cerrar esta pestaña y volver a Cuaderno del docente.'));
        const port = srv.address().port;
        finish(null, { code, state, redirectUri: 'http://127.0.0.1:' + port + '/callback' });
      } catch (e) {
        res.writeHead(500);
        res.end('Error');
        finish(e);
      }
    });

    function cleanup() {
      if (timer) { clearTimeout(timer); timer = null; }
      try { srv.close(); } catch (e) {}
      if (activeCancel === doCancel) activeCancel = null;
    }

    function finish(err, val) {
      if (settled) return;
      settled = true;
      cleanup();
      if (onDone) { try { onDone(); } catch (e) {} }
      if (err) reject(err);
      else resolve(val);
    }

    function doCancel() {
      finish(new Error('Autorización cancelada.'));
    }

    activeCancel = doCancel;
    srv.on('error', e => finish(e));
    srv.listen(0, '127.0.0.1', () => {
      const port = srv.address().port;
      const redirectUri = 'http://127.0.0.1:' + port + '/callback';
      const params = new URLSearchParams({
        client_id: String(opts.clientId || ''),
        redirect_uri: redirectUri,
        response_type: 'code',
        scope: String(opts.scope || 'https://www.googleapis.com/auth/drive.file'),
        access_type: 'offline',
        prompt: 'consent',
        code_challenge: String(opts.challenge || ''),
        code_challenge_method: String(opts.method || 'S256'),
        state: String(opts.state || '')
      });
      const authUrl = 'https://accounts.google.com/o/oauth2/v2/auth?' + params.toString();
      timer = setTimeout(() => finish(new Error('Tiempo de espera agotado para autorizar en el navegador.')), timeoutMs);
      try {
        if (openExternal) openExternal(authUrl, { port, redirectUri });
      } catch (e) {
        finish(e);
      }
    });
  });
}

module.exports = { startLoopbackAuth, cancelLoopbackAuth };
