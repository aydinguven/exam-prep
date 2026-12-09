// What the lab platforms share: running local commands, long jobs that outlive the page, waiting
// for nodes, and preparing nodes over ssh from this PC. Proxmox does the same work on its own host
// (lab/proxmox/create-lab.sh); every other platform is driven from this PC and uses this file.
import { spawn } from 'node:child_process';
import { nodeStateScript, parseNodeState, VM_KEYS } from '../lab-ops.mjs';
import {
  BOOTING_RE,
  findPublicKey,
  labUserOf,
  runSshScript,
  sshHint,
  VERIFY_SCRIPT,
  waitForCluster,
} from '../lab-provision.mjs';

export { VM_KEYS };

/** Platforms that find VMs by name call them `<cmd>-cp1`, so two courses never share a VM by accident. */
export const vmName = (course, key) => (key === 'template' ? course.templateName : `${course.cmd}-${key}`);
export const ipOf = (c, key) => ({ cp1: c.ipCp1, w1: c.ipW1, w2: c.ipW2 })[key];
export const nodeTarget = (c, key) => `${labUserOf(c)}@${ipOf(c, key)}`;

export const NO_KEY_MESSAGE =
  'No ssh public key found on this PC. Create one in PowerShell (accept the defaults), then try again:\n  ssh-keygen -t ed25519\n';

/** Collects what a step prints and passes it on as it comes. */
export function makeOut(onChunk) {
  let stdout = '';
  let stderr = '';
  return {
    write(text) {
      stdout += text;
      onChunk?.('stdout', text);
    },
    line(text = '') {
      this.write(text + '\n');
    },
    err(text) {
      stderr += text;
      onChunk?.('stderr', text);
    },
    /** For passing to a runner as its onChunk. */
    pipe: (stream, text) => {
      if (stream === 'stderr') stderr += text;
      else stdout += text;
      onChunk?.(stream, text);
    },
    done: (ok, exitCode = ok ? 0 : 1) => ({ ok, exitCode, stdout, stderr }),
    /** Ends the step with a message in the form the create progress view understands. */
    fail(message) {
      this.err(`ERROR: ${message}\n`);
      return this.done(false);
    },
  };
}

export const sleep = (ms, signal) =>
  new Promise((resolve) => {
    if (signal?.aborted) return resolve();
    const t = setTimeout(resolve, ms);
    signal?.addEventListener('abort', () => (clearTimeout(t), resolve()), { once: true });
  });

/**
 * Runs a program on this PC with an argument list (never through a shell, so no value is ever
 * interpreted as code). `env` is added to the environment; that is how passwords are passed.
 */
export function runLocal(command, args, { env, input, onChunk, signal, timeoutMs = 120_000, cwd } = {}) {
  return new Promise((resolve) => {
    let stdout = '';
    let stderr = '';
    let settled = false;
    let child;
    const finish = (code) => {
      if (settled) return;
      settled = true;
      clearTimeout(timeout);
      signal?.removeEventListener('abort', onAbort);
      resolve({ ok: code === 0, exitCode: code ?? 1, stdout, stderr });
    };
    const timeout = setTimeout(() => {
      child?.kill();
      const msg = `\nTimed out after ${Math.round(timeoutMs / 60000)} minutes.\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      finish(124);
    }, timeoutMs);
    const onAbort = () => {
      child?.kill();
      finish(130);
    };
    if (signal?.aborted) return finish(130);
    signal?.addEventListener('abort', onAbort, { once: true });
    try {
      child = spawn(command, args, {
        shell: false,
        cwd,
        env: { ...process.env, ...env },
        stdio: ['pipe', 'pipe', 'pipe'],
        windowsHide: true,
      });
    } catch (err) {
      stderr = `${command}: ${err.message}\n`;
      return finish(127);
    }
    child.stdin.on('error', () => {});
    child.stdin.end(input ?? '');
    child.stdout.on('data', (d) => {
      const text = d.toString();
      stdout += text;
      onChunk?.('stdout', text);
    });
    child.stderr.on('data', (d) => {
      const text = d.toString();
      stderr += text;
      onChunk?.('stderr', text);
    });
    child.on('error', (err) => {
      const msg = err.code === 'ENOENT' ? `${command} was not found on this PC.\n` : `${command}: ${err.message}\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      finish(127);
    });
    child.on('close', (code) => finish(code ?? 1));
  });
}

// ---- Jobs -------------------------------------------------------------------
// Creating VMs takes many minutes. A request from the page ends when the page closes, so the work
// runs as a job of the dev server instead, and any later request can read its output from the start.

const jobs = new Map();
const LOG_LIMIT = 2_000_000;

export const jobKey = (course, platform) => `${course.id}:${platform}`;

/** 'none' | 'running' | 'ok' | 'failed', as far as this dev server remembers. */
export function jobState(key) {
  const job = jobs.get(key);
  if (!job) return 'none';
  if (!job.result) return 'running';
  return job.result.ok ? 'ok' : 'failed';
}

/** Starts `run(onChunk, signal)` unless a job with this key is still going. Returns whether it started one. */
export function startJob(key, run) {
  if (jobState(key) === 'running') return false;
  const job = { log: '', listeners: new Set(), result: null, ac: new AbortController() };
  const emit = (stream, text) => {
    job.log = (job.log + text).slice(-LOG_LIMIT);
    for (const l of job.listeners) l(stream, text);
  };
  jobs.set(key, job);
  job.promise = Promise.resolve()
    .then(() => run(emit, job.ac.signal))
    .catch((err) => {
      emit('stderr', `ERROR: ${err.message}\n`);
      return { ok: false, exitCode: 1 };
    })
    .then((result) => {
      job.result = { ok: Boolean(result?.ok), exitCode: result?.exitCode ?? 1 };
      return job.result;
    });
  return true;
}

/** Replays a job's output so far and follows it to its end. Aborting only stops following. */
export async function followJob(key, onChunk, signal) {
  const job = jobs.get(key);
  if (!job) {
    const msg = 'No create run found. (Its output is kept by the dev server and is gone once that restarts.)\n';
    onChunk?.('stderr', msg);
    return { ok: false, exitCode: 1, stdout: '', stderr: msg };
  }
  if (job.log) onChunk?.('stdout', job.log);
  const listener = (stream, text) => onChunk?.(stream, text);
  job.listeners.add(listener);
  const aborted = new Promise((resolve) => signal?.addEventListener('abort', () => resolve(null), { once: true }));
  const result = await Promise.race([job.promise, aborted]);
  job.listeners.delete(listener);
  if (!result) return { ok: false, exitCode: 130, stdout: job.log, stderr: '' };
  return { ...result, stdout: job.log, stderr: '' };
}

/** Stops a running job and waits until it has let go. */
export async function stopJob(key) {
  const job = jobs.get(key);
  if (!job) return;
  if (!job.result) {
    job.ac.abort();
    await job.promise;
  }
  jobs.delete(key);
}

// ---- Nodes ------------------------------------------------------------------

const firstLine = (text) => String(text).split(/\r?\n/).map((l) => l.trim()).find(Boolean) ?? '';

/**
 * Waits until each node answers on ssh and its first-boot setup is over. Prints the same lines as
 * lab/proxmox/create-lab.sh, which the progress view reads.
 */
export async function waitForSsh(c, out, signal, { tries = 90, pauseMs = 4000 } = {}) {
  const keys = c.course.sshKeys;
  for (const key of VM_KEYS) {
    const ip = ipOf(c, key);
    out.write(`Waiting for ${ip} `);
    let up = false;
    let last = '';
    for (let i = 0; i < tries && !signal?.aborted; i++) {
      const res = await runSshScript(keys, nodeTarget(c, key), 'cloud-init status --wait >/dev/null 2>&1; true\n', undefined, signal, 10 * 60_000);
      if (res.ok) {
        up = true;
        break;
      }
      last = res.stderr;
      if (res.exitCode === 130) break;
      if (!(res.exitCode === 255 && BOOTING_RE.test(res.stderr))) {
        // Anything but "still booting" will not fix itself: a refused key, a changed host key.
        out.line();
        out.err(res.stderr);
        const hint = sshHint(res.stderr, nodeTarget(c, key), findPublicKey(keys)?.file, keys[0]);
        if (hint) out.err(hint);
        return out.fail(`${ip} (${key}) refused the ssh login: ${firstLine(res.stderr) || 'no message'}`);
      }
      out.write('.');
      await sleep(pauseMs, signal);
    }
    if (signal?.aborted) return out.done(false, 130);
    if (!up) {
      out.line();
      return out.fail(`${ip} did not come up. Check the console of ${key} and your network settings. Last answer: ${firstLine(last) || 'none'}`);
    }
    out.line(' up');
  }
  return null;
}

const PUB_RE = /^(ssh-|ecdsa-)[A-Za-z0-9@.-]+ [A-Za-z0-9+/=]+( [A-Za-z0-9@._+-]*)?$/;
const B64_RE = /^[A-Za-z0-9+/=]+$/;

/** Runs on cp1: makes the key the nodes use to reach each other, unless there is one, and prints it. */
export const nodeKeyScript = (course) => `set -eu
mkdir -p ~/.ssh && chmod 700 ~/.ssh
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N "" -C "${course.labTag}" -f ~/.ssh/id_ed25519
[ -f ~/.ssh/id_ed25519.pub ] || ssh-keygen -y -f ~/.ssh/id_ed25519 > ~/.ssh/id_ed25519.pub
echo "PUB $(cut -d' ' -f1,2 ~/.ssh/id_ed25519.pub) ${course.labTag}"
echo "KEY $(base64 -w0 ~/.ssh/id_ed25519)"
`;

/**
 * Runs on one node as the lab user: names for all three nodes, the shared key so they can ssh to
 * each other, and the node's own host name. A machine that already runs Kubernetes keeps its name,
 * because renaming it would break its cluster.
 */
export function nodePrepScript(c, key, pub, keyB64) {
  if (!PUB_RE.test(pub) || !B64_RE.test(keyB64)) throw new Error('The key read from cp1 is not a valid ssh key.');
  const tag = c.course.labTag;
  return `set -eu
NAME='${key}'
PUB='${pub}'
if ! sudo -n true 2>/dev/null; then
  echo "ERROR: $(whoami) on ${ipOf(c, key)} cannot use sudo without a password, which the lab needs."
  exit 1
fi
for f in /etc/hosts /etc/cloud/templates/hosts.${c.course.os.hostsFamily ?? 'debian'}.tmpl; do
  [ -f "$f" ] || continue
  sudo sed -i '/# ${tag}$/d' "$f"
  printf '%s cp1 # ${tag}\\n%s w1 # ${tag}\\n%s w2 # ${tag}\\n' '${c.ipCp1}' '${c.ipW1}' '${c.ipW2}' | sudo tee -a "$f" >/dev/null
done
mkdir -p ~/.ssh && chmod 700 ~/.ssh
touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
grep -qxF "$PUB" ~/.ssh/authorized_keys || printf '%s\\n' "$PUB" >> ~/.ssh/authorized_keys
if [ -f ~/.ssh/id_ed25519 ] && [ "$(ssh-keygen -y -f ~/.ssh/id_ed25519 2>/dev/null | cut -d' ' -f1,2)" != "$(printf '%s' "$PUB" | cut -d' ' -f1,2)" ]; then
  mv -f ~/.ssh/id_ed25519 ~/.ssh/id_ed25519.before-lab
  [ ! -f ~/.ssh/id_ed25519.pub ] || mv -f ~/.ssh/id_ed25519.pub ~/.ssh/id_ed25519.before-lab.pub
  echo "  the key that was in ~/.ssh/id_ed25519 is kept as ~/.ssh/id_ed25519.before-lab"
fi
( umask 077; printf '%s' '${keyB64}' | base64 -d > ~/.ssh/id_ed25519.new )
mv -f ~/.ssh/id_ed25519.new ~/.ssh/id_ed25519
printf '%s\\n' "$PUB" > ~/.ssh/id_ed25519.pub
grep -qx 'Host cp1 w1 w2' ~/.ssh/config 2>/dev/null || printf 'Host cp1 w1 w2\\n  StrictHostKeyChecking accept-new\\n' >> ~/.ssh/config
chmod 600 ~/.ssh/config
# A node that was rebuilt has a new host key; forget the old ones so ssh between nodes keeps working.
for h in cp1 w1 w2 ${c.ipCp1} ${c.ipW1} ${c.ipW2}; do ssh-keygen -R "$h" >/dev/null 2>&1 || true; done
if [ "$(hostname)" != "$NAME" ]; then
  if [ -e /etc/kubernetes/kubelet.conf ]; then
    echo "  warn  this machine is called $(hostname), not $NAME, and already runs Kubernetes, so its name is left alone. Tasks that name the node $NAME will not match it."
  else
    old="$(hostname)"
    sudo hostnamectl set-hostname "$NAME"
    if [ -d /etc/cloud/cloud.cfg.d ]; then echo 'preserve_hostname: true' | sudo tee /etc/cloud/cloud.cfg.d/99-${tag}-hostname.cfg >/dev/null; fi
    sudo sed -i "s/^127\\.0\\.1\\.1[[:space:]].*/127.0.1.1 $NAME/" /etc/hosts
    echo "  renamed from $old to $NAME"
  fi
fi
`;
}

/** Gives the three nodes their names and the shared key, from this PC. Ends with the line the progress view waits for. */
export async function prepareNodes(c, out, signal) {
  const keys = c.course.sshKeys;
  const made = await runSshScript(keys, nodeTarget(c, 'cp1'), nodeKeyScript(c.course), undefined, signal, 60_000);
  const pub = /^PUB (.+)$/m.exec(made.stdout)?.[1]?.trim();
  const keyB64 = /^KEY (\S+)$/m.exec(made.stdout)?.[1];
  if (!made.ok || !pub || !keyB64) {
    out.err(made.stderr);
    return out.fail(`could not prepare the nodes' shared ssh key on ${c.ipCp1}: ${firstLine(made.stderr) || 'no answer'}`);
  }
  for (const key of VM_KEYS) {
    out.line(`Setting up names and keys on ${ipOf(c, key)} ...`);
    const res = await runSshScript(keys, nodeTarget(c, key), nodePrepScript(c, key, pub, keyB64), out.pipe, signal, 120_000);
    if (res.exitCode === 130) return out.done(false, 130);
    if (!res.ok) {
      if (/ERROR: /.test(res.stdout)) return out.done(false);
      return out.fail(`setting up ${ipOf(c, key)} (${key}) failed: ${firstLine(res.stderr) || `exit ${res.exitCode}`}`);
    }
  }
  out.line(`
Lab VMs are ready:
  cp1  ${c.ipCp1}   (control plane)
  w1   ${c.ipW1}   (worker)
  w2   ${c.ipW2}   (worker)

From your PC:  ssh ${nodeTarget(c, 'cp1')}`);
  return out.done(true);
}

/** What cp1 says about the other nodes and the course command, when it can be asked. */
export async function readNodes(course, c, signal) {
  const keys = course.sshKeys;
  const target = nodeTarget(c, 'cp1');
  const node = await runSshScript(keys, target, nodeStateScript(course), undefined, signal, 30_000);
  if (node.ok) return { nodes: parseNodeState(node.stdout), nodesError: '' };
  return {
    nodes: null,
    nodesError:
      (node.stderr.trim() || `ssh exited with code ${node.exitCode}`) + sshHint(node.stderr, target, findPublicKey(keys)?.file, keys[0]),
  };
}

/** An empty answer about the VMs, filled in by each platform. */
export function blankVms(ids, withTemplate) {
  const vms = {};
  for (const key of [...(withTemplate ? ['template'] : []), ...VM_KEYS]) {
    vms[key] = { id: ids[key], status: 'unknown', name: '', detail: '' };
  }
  return vms;
}

/** Combines what each VM reported about its snapshots: [{ name, time, on: [keys] }], oldest first. */
export function mergeSnapshots(perVm) {
  const byName = new Map();
  for (const key of VM_KEYS) {
    const list = perVm[key];
    if (!list) return null;
    for (const s of list) {
      const entry = byName.get(s.name) ?? { name: s.name, time: 0, on: [] };
      entry.on.push(key);
      entry.time = Math.max(entry.time, Number(s.time) || 0);
      byName.set(s.name, entry);
    }
  }
  return [...byName.values()].sort((a, b) => a.time - b.time);
}

/**
 * The steps every PC-driven platform runs the same way. `driver` supplies the parts that differ:
 * preflight, create, destroy, power, snapshot (each takes a context and returns a step result).
 */
export async function runDriverStep(driver, course, step, c, onChunk, signal, extras, secrets) {
  const out = makeOut(onChunk);
  const pub = findPublicKey(course.sshKeys);
  if (!pub) {
    out.err(NO_KEY_MESSAGE);
    return out.done(false);
  }
  const ctx = { course, c, out, signal, secrets, pub, extras };
  const key = jobKey(course, c.platform);
  const need = (cap) => {
    if (!driver.meta.caps[cap]) throw new Error(`${driver.meta.label} has no ${cap} here.`);
  };

  if (step === 'preflight') return driver.preflight(ctx);
  if (step === 'create') {
    startJob(key, (emit, jobSignal) => driver.create({ ...ctx, out: makeOut(emit), signal: jobSignal }));
    return followJob(key, onChunk, signal);
  }
  if (step === 'create-attach') return followJob(key, onChunk, signal);
  if (step === 'verify') {
    const res = await runSshScript(course.sshKeys, nodeTarget(c, 'cp1'), VERIFY_SCRIPT, onChunk, signal, 120_000);
    if (!res.ok && res.exitCode !== 130) {
      const hint = sshHint(res.stderr, nodeTarget(c, 'cp1'), pub.file, course.sshKeys[0]);
      if (hint) onChunk?.('stderr', hint);
    }
    return res;
  }
  if (step === 'snapshot') {
    need('snapshots');
    return driver.snapshot(ctx, 'save', 'fresh-vms', { keep: true });
  }
  if (step === 'destroy') {
    need('destroy');
    if (jobState(key) === 'running') out.line('Stopping the running create ...');
    await stopJob(key);
    return driver.destroy(ctx, extras.targets);
  }
  if (step === 'power-on' || step === 'power-off') {
    need('power');
    const res = await driver.power(ctx, step === 'power-on' ? 'on' : 'off');
    if (step === 'power-on' && res.ok) return waitForCluster(c, pub, onChunk, signal);
    return res;
  }
  if (step.startsWith('snap-')) {
    need('snapshots');
    return driver.snapshot(ctx, step.slice('snap-'.length), extras.name, {});
  }
  throw new Error(`Unsupported step: ${step}`);
}
