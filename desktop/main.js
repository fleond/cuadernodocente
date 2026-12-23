const { app, BrowserWindow, Menu, ipcMain, shell } = require('electron');
const path = require('path');
const { netRequest } = require('./net');
const { startLoopbackAuth, cancelLoopbackAuth } = require('./oauth');

if (process.platform === 'linux') app.commandLine.appendSwitch('no-sandbox');
if (!app.requestSingleInstanceLock()) { app.quit(); }

let win;
function crear() {
  win = new BrowserWindow({
    width: 1280, height: 860, minWidth: 420, minHeight: 600,
    backgroundColor: '#F5F6F2', title: 'Cuaderno del docente',
    icon: path.join(__dirname, 'build', 'icon.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false, sandbox: true }
  });
  win.loadFile(path.join(__dirname, 'app', 'index.html'));
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e, url) => { if (/^https?:/.test(url)) { e.preventDefault(); shell.openExternal(url); } });
}

ipcMain.handle('net', async (_e, method, url, headers, o) => {
  try { return await netRequest(method, url, headers, o); }
  catch (err) { return { status: 0, data: String(err && err.message || err), headers: {} }; }
});
ipcMain.handle('oauth-pkce', async (_e, opts) => {
  return await startLoopbackAuth(
    opts,
    url => shell.openExternal(url),
    () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } }
  );
});
ipcMain.handle('oauth-cancel', () => { cancelLoopbackAuth(); return true; });

app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.whenReady().then(() => {
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    { label: 'Ver', submenu: [{ role: 'reload', label: 'Recargar' }, { role: 'togglefullscreen', label: 'Pantalla completa' }, { type: 'separator' }, { role: 'zoomIn', label: 'Acercar' }, { role: 'zoomOut', label: 'Alejar' }, { role: 'resetZoom', label: 'Tamaño normal' }] },
    { label: 'Salir', submenu: [{ role: 'quit', label: 'Cerrar el cuaderno' }] }
  ]));
  crear();
  app.on('activate', () => { if (!BrowserWindow.getAllWindows().length) crear(); });
});
app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
