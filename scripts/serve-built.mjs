// The built app with its lab: serves dist/ on http://127.0.0.1:5173/ and answers /__lab/* with the
// same lab bridge `npm start` uses, so lab machines and AWS lab tasks work without Vite.
//
//   npm run build && npm run serve
//
// The Windows package runs this file with its own node.exe. Options (environment):
//   EXAM_PREP_NO_BROWSER=1   do not open the browser
//   EXAM_PREP_PORT=5180      another port (progress is stored per address in the browser)
import http from 'node:http';
import { existsSync, readFileSync, statSync } from 'node:fs';
import { dirname, extname, join, resolve, sep } from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { labBridgePlugin } from './lab-bridge.mjs';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const DIST = join(ROOT, 'dist');
const HOST = '127.0.0.1';
const PORT = Number(process.env.EXAM_PREP_PORT) || 5173;
const ORIGIN = `http://${HOST}:${PORT}/`;
// Requests must name this server: a page on another site that points its own name at 127.0.0.1
// (DNS rebinding) is refused before it reaches the lab.
const HOSTS = new Set([`127.0.0.1:${PORT}`, `localhost:${PORT}`]);

if (!existsSync(join(DIST, 'index.html'))) {
  console.log(`No built app in ${DIST}. Run npm run build first.`);
  process.exit(1);
}

// ---- A minimal connect: what the lab bridge needs from Vite's dev server ----------------------

const stack = [];
const middlewares = {
  use(path, fn) {
    stack.push({ path: path.replace(/\/+$/, ''), fn });
  },
};

/** Runs the middlewares mounted on the request's path, in order, like connect (mount path stripped). */
function runStack(req, res, done) {
  const original = req.url ?? '/';
  const pathname = original.split('?')[0];
  let i = 0;
  const next = (err) => {
    req.url = original;
    if (err) return fail(res, err);
    while (i < stack.length) {
      const { path, fn } = stack[i++];
      if (pathname !== path && !pathname.startsWith(`${path}/`)) continue;
      const rest = original.slice(path.length);
      req.url = rest.startsWith('/') ? rest : `/${rest}`;
      req.originalUrl = original;
      try {
        const out = fn(req, res, next);
        if (out && typeof out.catch === 'function') out.catch(next);
      } catch (e) {
        next(e);
      }
      return;
    }
    done();
  };
  next();
}

function fail(res, err) {
  console.error(err);
  if (res.headersSent) return res.end();
  res.writeHead(500, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify({ ok: false, error: String(err?.message ?? err) }));
}

// ---- Static files -------------------------------------------------------------------------------

const TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
};

function serveStatic(req, res) {
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.writeHead(405);
    return res.end();
  }
  let name;
  try {
    name = decodeURIComponent(new URL(req.url ?? '/', ORIGIN).pathname).replace(/^\/+/, '');
  } catch {
    res.writeHead(400);
    return res.end();
  }
  let file = resolve(DIST, name || 'index.html');
  const inside = file === DIST || file.startsWith(DIST + sep);
  const isFile = inside && existsSync(file) && statSync(file).isFile();
  if (!isFile) {
    // The app routes in the browser: any page path gets index.html, a missing asset gets 404.
    if (name.startsWith('__lab/') || extname(name)) {
      res.writeHead(404, { 'Content-Type': 'text/plain' });
      return res.end('Not found');
    }
    file = join(DIST, 'index.html');
  }
  res.writeHead(200, {
    'Content-Type': TYPES[extname(file)] || 'application/octet-stream',
    'Cache-Control': file.includes(`${sep}assets${sep}`) ? 'public, max-age=31536000, immutable' : 'no-cache',
    'X-Content-Type-Options': 'nosniff',
  });
  res.end(req.method === 'HEAD' ? undefined : readFileSync(file));
}

// ---- Server -------------------------------------------------------------------------------------

const httpServer = http.createServer((req, res) => {
  if (!HOSTS.has(String(req.headers.host ?? '').toLowerCase())) {
    res.writeHead(403, { 'Content-Type': 'text/plain' });
    return res.end(`Open the app at ${ORIGIN}`);
  }
  runStack(req, res, () => serveStatic(req, res));
});
// Answers of the lab (a VM create, a complete cleanup) can stream for many minutes.
httpServer.requestTimeout = 0;
httpServer.headersTimeout = 60_000;

labBridgePlugin(ROOT).configureServer({ middlewares, httpServer });

function openBrowser() {
  if (process.env.EXAM_PREP_NO_BROWSER) return;
  const [cmd, args] =
    process.platform === 'win32' ? ['cmd.exe', ['/c', 'start', '""', ORIGIN]] : process.platform === 'darwin' ? ['open', [ORIGIN]] : ['xdg-open', [ORIGIN]];
  try {
    spawn(cmd, args, { detached: true, stdio: 'ignore', windowsHide: true, windowsVerbatimArguments: true }).on('error', () => {}).unref();
  } catch {
    /* the address is printed anyway */
  }
}

function waitForKey() {
  if (!process.stdin.isTTY) return setTimeout(() => process.exit(1), 15000);
  console.log('Press Enter to close this window.');
  process.stdin.once('data', () => process.exit(1));
}

httpServer.on('error', (err) => {
  if (err.code === 'EADDRINUSE') {
    console.log(`Port ${PORT} is already in use.`);
    console.log('Exam prep may already be running (this window or `npm start`): opening it in the browser.');
    console.log('If the page does not load, close the program that uses the port and start this one again.');
    openBrowser();
  } else {
    console.log(`Could not start: ${err.message}`);
  }
  waitForKey();
});

httpServer.listen(PORT, HOST, () => {
  console.log(`Exam prep is running at ${ORIGIN}`);
  console.log('Keep this window open while you study and while lab actions run. Close it to stop the app.');
  console.log('Your progress is stored in the browser, not in this program.');
  openBrowser();
});

const stop = () => httpServer.close(() => process.exit(0));
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
