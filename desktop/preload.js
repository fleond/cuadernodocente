const { contextBridge, ipcRenderer } = require('electron');
// La app usa window.__net para peticiones a Google Drive y window.__oauthPkce para OAuth PKCE.
contextBridge.exposeInMainWorld('__net', (method, url, headers, o) => {
  const safe = {};
  if (o) {
    if (o.form) safe.form = o.form;
    if (o.json) safe.json = o.json;
    if (o.body != null) safe.body = o.body;
    if (o.timeoutMs != null) safe.timeoutMs = o.timeoutMs;
  }
  return ipcRenderer.invoke('net', method, url, headers || {}, safe);
});
contextBridge.exposeInMainWorld('__oauthPkce', opts => ipcRenderer.invoke('oauth-pkce', opts || {}));
contextBridge.exposeInMainWorld('__oauthCancel', () => ipcRenderer.invoke('oauth-cancel'));
contextBridge.exposeInMainWorld('__escritorio', { plataforma: process.platform });
