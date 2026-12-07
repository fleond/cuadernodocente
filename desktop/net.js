// Peticiones de red hechas desde el proceso principal (sin restricciones CORS del navegador).
async function netRequest(method, url, headers, o) {
  o = o || {};
  if (!/^https:\/\/(oauth2|www)\.googleapis\.com\//.test(url)) {
    return { status: 0, data: 'Dirección no permitida' };
  }
  let body;
  if (o.form) body = new URLSearchParams(o.form).toString();
  else if (o.json) body = JSON.stringify(o.json);
  else if (o.body != null) body = typeof o.body === 'string' ? o.body : JSON.stringify(o.body);
  if (method === 'GET' || method === 'HEAD') body = undefined;
  const res = await fetch(url, { method, headers: headers || {}, body });
  const tx = await res.text();
  let data = tx;
  try { data = JSON.parse(tx); } catch (e) {}
  return { status: res.status, data };
}
module.exports = { netRequest };
