const { app, BrowserWindow, net, protocol } = require('electron');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { productName, gameId } = require('./package.json');

const profile = path.join(process.env.LOCALAPPDATA || app.getPath('appData'), 'Game Library', 'Saves', gameId);
const { mkdirSync } = require('node:fs');
mkdirSync(profile, { recursive: true });
app.setPath('userData', profile);
protocol.registerSchemesAsPrivileged([
  { scheme: 'game', privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true } }
]);

if (!app.requestSingleInstanceLock()) app.quit();
else app.whenReady().then(() => {
  const root = path.join(__dirname, 'game');
  protocol.handle('game', request => {
    const url = new URL(request.url);
    const file = path.resolve(root, '.' + decodeURIComponent(url.pathname));
    if (url.hostname !== 'local' || !file.startsWith(root + path.sep))
      return new Response('File unavailable', { status: 404 });
    return net.fetch(pathToFileURL(file).href);
  });
  const window = new BrowserWindow({
    width: 1280, height: 800, minWidth: 800, minHeight: 600, title: productName,
    autoHideMenuBar: true,
    webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false }
  });
  window.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  window.webContents.on('will-navigate', (event, url) => {
    if (!url.startsWith('game://local/')) event.preventDefault();
  });
  window.loadURL('game://local/index.html');
});
app.on('window-all-closed', () => app.quit());
