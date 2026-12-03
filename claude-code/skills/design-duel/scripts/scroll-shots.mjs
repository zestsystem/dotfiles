// Scroll-by-viewport screenshots through Chrome DevTools Protocol.
// Usage: node scroll-shots.mjs <url> <outPrefix> <width> <height> [mobile]
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const [, , url, prefix, w, h, mobile] = process.argv;
const width = Number(w), height = Number(h);
const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'cdp-'));
const chromeBin = process.env.CHROME_BIN || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const chrome = spawn(chromeBin, [
    '--headless=new', '--disable-gpu', '--hide-scrollbars', '--remote-debugging-port=0', `--user-data-dir=${prof}`, 'about:blank',
], { stdio: 'ignore', detached: true }); // own process group, so cleanup reaches every Chrome helper
// Always kill Chrome and remove its profile, on success, throw, timeout or signal: orphans pin CPUs.
let cleaned = false;
const cleanup = () => {
    if (cleaned) return; cleaned = true;
    try { process.kill(-chrome.pid, 'SIGKILL'); } catch { try { chrome.kill('SIGKILL'); } catch {} }
    const until = Date.now() + 3000; // wait for the group to die before removing its profile
    while (Date.now() < until) { try { process.kill(-chrome.pid, 0); } catch { break; } }
    try { fs.rmSync(prof, { recursive: true, force: true, maxRetries: 10, retryDelay: 100 }); }
    catch (e) { console.error(`scroll-shots: could not remove ${prof}: ${e.message}`); }
};
process.on('exit', cleanup);
for (const sig of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(sig, () => { cleanup(); process.exit(130); });
const fail = (msg) => { console.error(`scroll-shots: ${msg}`); cleanup(); process.exit(1); };
process.on('uncaughtException', (e) => fail(e?.stack || String(e)));
process.on('unhandledRejection', (e) => fail(e?.stack || String(e)));
setTimeout(() => fail('timed out after 5 minutes'), 5 * 60 * 1000).unref();
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
// Chrome writes the port it really bound into its own profile, so we never attach to another browser.
let target, port;
for (let i = 0; i < 50 && !target; i++) {
    await sleep(200);
    try { port ??= Number(fs.readFileSync(path.join(prof, 'DevToolsActivePort'), 'utf8').split('\n')[0]) || undefined; } catch {}
    if (!port) continue;
    try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page'); } catch {}
}
if (!target) fail('Chrome never exposed a page target');
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener('open', r));
let id = 0; const pending = new Map();
ws.addEventListener('message', (e) => { const m = JSON.parse(e.data); if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result); pending.delete(m.id); } });
const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: Boolean(mobile) });
await send('Page.enable');
await send('Page.navigate', { url });
await sleep(6000);
const total = (await send('Runtime.evaluate', { expression: 'document.documentElement.scrollHeight', returnByValue: true })).result.value;
let n = 0;
for (let y = 0; y < total; y += height) {
    await send('Runtime.evaluate', { expression: `window.scrollTo(0, ${y})` });
    await sleep(1200);
    const { data } = await send('Page.captureScreenshot', { format: 'jpeg', quality: 70 });
    fs.writeFileSync(`${prefix}-${String(n++).padStart(2, '0')}.jpg`, Buffer.from(data, 'base64'));
}
console.log('shots', n, 'height', total);
ws.close(); cleanup();
