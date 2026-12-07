const { contextBridge, ipcRenderer } = require('electron');
// La app usa window.__net para sus peticiones a Google Drive.
contextBridge.exposeInMainWorld('__net', (method, url, headers, o) => {
  const safe = {};
  if (o) { if (o.form) safe.form = o.form; if (o.json) safe.json = o.json; if (o.body != null) safe.body = o.body; }
  return ipcRenderer.invoke('net', method, url, headers || {}, safe);
});
contextBridge.exposeInMainWorld('__escritorio', { plataforma: process.platform });
