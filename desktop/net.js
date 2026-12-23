// Peticiones de red hechas desde el proceso principal (sin restricciones CORS del navegador).
async function netRequest(method, url, headers, o) {
  o = o || {};
  if (!/^https:\/\/(oauth2|www)\.googleapis\.com\//.test(url)) {
    return { status: 0, data: 'Dirección no permitida', headers: {} };
  }
  let body;
  if (o.form) body = new URLSearchParams(o.form).toString();
  else if (o.json) body = JSON.stringify(o.json);
  else if (o.body != null) body = typeof o.body === 'string' ? o.body : JSON.stringify(o.body);
  if (method === 'GET' || method === 'HEAD') body = undefined;

  const timeoutMs = Math.max(2000, Math.min(120000, Number(o.timeoutMs) || 25000));
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    const res = await fetch(url, { method, headers: headers || {}, body, signal: ctrl.signal });
    const tx = await res.text();
    let data = tx;
    try { data = JSON.parse(tx); } catch (e) {}
    return {
      status: res.status,
      data,
      headers: {
        date: (res.headers && res.headers.get && res.headers.get('date')) || '',
        etag: (res.headers && res.headers.get && res.headers.get('etag')) || ''
      }
    };
  } catch (err) {
    if (err && err.name === 'AbortError') {
      return { status: 0, data: 'timeout: tiempo de espera agotado', headers: {} };
    }
    throw err;
  } finally {
    clearTimeout(timer);
  }
}
module.exports = { netRequest };
