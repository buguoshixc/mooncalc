// Headless smoke: serve playground/, load smoke.html in Chromium, wait for the
// #done verdict via the DevTools protocol (Node built-in WebSocket, zero npm deps).
// Chromium resolution: $PLAYWRIGHT_CHROMIUM, then playwright-chromium/chromium on
// PATH, then the Playwright browser cache (~/.cache/ms-playwright/chromium-*).
import http from 'node:http';
import { readFileSync, existsSync, readdirSync } from 'node:fs';
import { spawn } from 'node:child_process';
import { homedir } from 'node:os';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '../playground');
const home = homedir();

function findOnPath(name) {
  for (const dir of (process.env.PATH ?? '').split(path.delimiter)) {
    const candidate = path.join(dir, name);
    if (dir && existsSync(candidate)) return candidate;
  }
  return null;
}

function resolveChromium() {
  const explicit = process.env.PLAYWRIGHT_CHROMIUM;
  if (explicit) return explicit;
  for (const name of ['playwright-chromium', 'chromium', 'chromium-browser', 'google-chrome', 'google-chrome-stable']) {
    const found = findOnPath(name);
    if (found) return found;
  }
  const localWrapper = path.join(home, '.local/bin/playwright-chromium');
  if (existsSync(localWrapper)) return localWrapper;
  const cache = path.join(home, '.cache/ms-playwright');
  if (existsSync(cache)) {
    const dirs = readdirSync(cache).filter((d) => d.startsWith('chromium-')).sort().reverse();
    for (const dir of dirs) {
      for (const rel of ['chrome-linux64/chrome', 'chrome-linux/chrome', 'chrome-headless-shell-linux64/chrome-headless-shell']) {
        const candidate = path.join(cache, dir, rel);
        if (existsSync(candidate)) return candidate;
      }
    }
  }
  return null;
}

const chrome = resolveChromium();
if (!chrome) {
  console.error('SMOKE FAIL: no Chromium found. Install playwright Chromium or set PLAYWRIGHT_CHROMIUM=/path/to/chrome');
  process.exit(1);
}

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript',
  '.wasm': 'application/wasm',
};
const server = http.createServer((req, res) => {
  const urlPath = decodeURIComponent(req.url.split('?')[0]);
  const file = path.normalize(path.join(root, urlPath === '/' ? 'index.html' : urlPath));
  const rel = path.relative(root, file);
  if (rel.startsWith('..') || path.isAbsolute(rel) || !existsSync(file)) {
    res.writeHead(404);
    res.end('not found');
    return;
  }
  res.writeHead(200, { 'Content-Type': types[path.extname(file)] ?? 'application/octet-stream' });
  res.end(readFileSync(file));
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const port = server.address().port;

// Grab a free port for the DevTools endpoint.
const probe = http.createServer();
await new Promise((r) => probe.listen(0, '127.0.0.1', r));
const dbgPort = probe.address().port;
await new Promise((r) => probe.close(r));

const child = spawn(chrome, [
  '--headless',
  '--no-sandbox',
  '--disable-gpu',
  `--remote-debugging-port=${dbgPort}`,
  `http://127.0.0.1:${port}/smoke.html`,
], { stdio: ['ignore', 'ignore', 'pipe'] });
let chromeErr = '';
let childError = null;
let childExit = null;
child.stderr.on('data', (d) => { chromeErr += d; });
child.on('error', (err) => { childError = err; });
child.on('exit', (code, signal) => { childExit = { code, signal }; });

const deadline = Date.now() + 90_000;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function findPageWs() {
  while (Date.now() < deadline) {
    if (childError) throw childError;
    if (childExit) {
      throw new Error(`Chromium exited early (code=${childExit.code}, signal=${childExit.signal}): ${chromeErr.slice(-500)}`);
    }
    try {
      const list = await (await fetch(`http://127.0.0.1:${dbgPort}/json/list`)).json();
      const page = list.find((t) => t.type === 'page' && t.url.includes('/smoke.html'));
      if (page) return page.webSocketDebuggerUrl;
    } catch {}
    await sleep(200);
  }
  throw new Error('DevTools page target never appeared');
}

let verdict = null;
let items = [];
try {
  const ws = new WebSocket(await findPageWs());
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  let nextId = 1;
  const pending = new Map();
  ws.onmessage = (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) {
      pending.get(msg.id)(msg);
      pending.delete(msg.id);
    }
  };
  const evaluate = (expression) => new Promise((res, rej) => {
    const id = nextId++;
    pending.set(id, (msg) => {
      if (msg.error) rej(new Error(msg.error.message));
      else if (msg.result.exceptionDetails) rej(new Error(JSON.stringify(msg.result.exceptionDetails)));
      else res(msg.result.result.value);
    });
    ws.send(JSON.stringify({ id, method: 'Runtime.evaluate', params: { expression, returnByValue: true } }));
  });
  while (Date.now() < deadline) {
    // The CDP target can appear before smoke.html is parsed, so #done may be
    // null for the first probe; treat that as still loading and retry.
    const state = await evaluate(
      'JSON.stringify((() => { const d = document.getElementById("done");' +
      ' return {done: d ? d.textContent : null,' +
      ' items: [...document.querySelectorAll("#results li")].map(li => li.textContent)}; })())',
    );
    const { done, items: list } = JSON.parse(state);
    if (done === null) { await sleep(250); continue; }
    if (done !== 'RUNNING') { verdict = done; items = list; break; }
    await sleep(250);
  }
  ws.close();
} catch (err) {
  console.error('SMOKE FAIL:', err.message);
} finally {
  child.kill();
  server.close();
}

for (const item of items) console.log(item);
if (verdict === 'SMOKE PASS') {
  console.log('SMOKE PASS');
  process.exit(0);
}
console.error(verdict ?? 'SMOKE FAIL: timed out waiting for verdict');
if (!verdict) console.error(chromeErr.slice(-1500));
process.exit(1);
