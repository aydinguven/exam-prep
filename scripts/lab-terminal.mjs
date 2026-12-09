// Interactive shells for the in-app terminal. Each session is `ssh -tt` to a lab node: -tt makes
// the node allocate a real terminal even though this side is only pipes, so no native add-on is
// needed. The window size is set from outside with `stty -F <that terminal>`, which also tells
// whatever is running (vim, top, kubectl edit) to redraw.
import { spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { validateHost } from './lab-bridge.mjs';
import { identityArgs, sshHint } from './lab-provision.mjs';

export const MAX_TERMINALS = 3;
const MARKER = '__LAB_TTY__';
const TTY_RE = /^\/dev\/pts\/\d+$/;
const SSH_BASE = ['-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8', '-o', 'StrictHostKeyChecking=accept-new'];

const sessions = new Map();

export function clampSize(cols, rows) {
  const n = (v, lo, hi, d) => (Number.isInteger(v) ? Math.min(hi, Math.max(lo, v)) : d);
  return { cols: n(cols, 20, 400, 100), rows: n(rows, 5, 200, 30) };
}

export function remoteCommand(cols, rows) {
  const s = clampSize(cols, rows);
  return `export TERM=xterm-256color; stty rows ${s.rows} cols ${s.cols} 2>/dev/null; echo "${MARKER}$(tty)"; exec bash -l`;
}

/**
 * Removes the line that announces the session's terminal device from the start of the output
 * and reports the device. The line can arrive split across chunks, so output is held back until
 * it is complete; `flush()` releases whatever is held if it never comes.
 */
export function createMarkerFilter(onTty) {
  let held = Buffer.alloc(0);
  let done = false;
  return {
    push(chunk) {
      if (done) return chunk;
      held = Buffer.concat([held, chunk]);
      const text = held.toString('latin1');
      const at = text.indexOf(MARKER);
      if (at < 0) {
        // Nothing that could still become the marker: let it through.
        if (held.length > 4096) return this.flush();
        return Buffer.alloc(0);
      }
      const end = text.indexOf('\n', at);
      if (end < 0) return Buffer.alloc(0);
      const tty = text.slice(at + MARKER.length, end).trim();
      if (TTY_RE.test(tty)) onTty(tty);
      const out = Buffer.concat([held.subarray(0, at), held.subarray(end + 1)]);
      held = Buffer.alloc(0);
      done = true;
      return out;
    },
    flush() {
      const out = held;
      held = Buffer.alloc(0);
      done = true;
      return out;
    },
  };
}

/**
 * Starts a shell on `host`. onData gets raw bytes; onExit gets the exit code and a hint for failures.
 * `keys` are the ssh key names of the course the terminal was opened from.
 */
export function openTerminal({ host, cols, rows, keys = [] }, onData, onExit) {
  const target = String(host ?? '').trim();
  if (!validateHost(target)) throw new Error('Invalid SSH host. Use user@host or an SSH host alias.');
  if (sessions.size >= MAX_TERMINALS) throw new Error(`At most ${MAX_TERMINALS} terminals can be open at once.`);

  const id = randomBytes(18).toString('hex');
  const child = spawn(
    'ssh',
    [...identityArgs(keys), ...SSH_BASE, '-o', 'ServerAliveInterval=30', '-tt', target, remoteCommand(cols, rows)],
    { shell: false, stdio: ['pipe', 'pipe', 'pipe'] },
  );
  const session = { id, host: target, keys, child, tty: null, pendingSize: null };
  sessions.set(id, session);

  let stderr = '';
  const filter = createMarkerFilter((tty) => {
    session.tty = tty;
    if (session.pendingSize) resizeTerminal(id, session.pendingSize.cols, session.pendingSize.rows);
  });
  const emit = (buf) => {
    if (buf.length) onData(buf);
  };
  const fallback = setTimeout(() => emit(filter.flush()), 5000);

  child.stdin.on('error', () => {});
  child.stdout.on('data', (d) => emit(filter.push(d)));
  child.stderr.on('data', (d) => {
    stderr += d.toString();
    // ssh's own messages use bare newlines; a terminal needs a carriage return as well.
    emit(Buffer.from(d.toString().replace(/\r?\n/g, '\r\n')));
  });
  const finish = (code) => {
    if (!sessions.has(id)) return;
    sessions.delete(id);
    clearTimeout(fallback);
    emit(filter.flush());
    onExit(code ?? 1, code === 0 ? '' : sshHint(stderr, target, undefined, keys[0]));
  };
  child.on('error', (err) => {
    stderr += err.message;
    emit(Buffer.from(`ssh error: ${err.message}\r\n`));
    finish(1);
  });
  child.on('close', finish);

  return {
    id,
    pause: () => child.stdout.pause(),
    resume: () => child.stdout.resume(),
    kill: () => closeTerminal(id),
  };
}

export function writeTerminal(id, data) {
  const s = sessions.get(id);
  if (!s || typeof data !== 'string' || !data) return false;
  if (!s.child.stdin.destroyed) s.child.stdin.write(data, 'utf8');
  return true;
}

export function resizeTerminal(id, cols, rows) {
  const s = sessions.get(id);
  if (!s) return false;
  const size = clampSize(cols, rows);
  if (!s.tty) {
    s.pendingSize = size;
    return true;
  }
  s.pendingSize = null;
  const child = spawn(
    'ssh',
    [...identityArgs(s.keys), ...SSH_BASE, s.host, `stty -F ${s.tty} rows ${size.rows} cols ${size.cols}`],
    { shell: false, stdio: 'ignore' },
  );
  child.on('error', () => {});
  return true;
}

export function closeTerminal(id) {
  const s = sessions.get(id);
  if (!s) return false;
  s.child.kill();
  return true;
}

export function closeAllTerminals() {
  for (const s of sessions.values()) s.child.kill();
}

export const terminalCount = () => sessions.size;
