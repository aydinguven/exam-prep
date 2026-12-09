// Lab setup wizard backend for Proxmox: creates the three lab VMs on a Proxmox host over SSH.
// The other platforms live in scripts/platforms/ and reuse the ssh runner and the checks here.
// Every remote script is sent on stdin to `bash -s`, and every value that reaches a
// script is validated here first, so nothing from the browser is interpolated unchecked.
import { spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { renderCoreLab } from './courses.mjs';
import { validateHost } from './lab-bridge.mjs';
import {
  clusterWaitScript,
  createAttachScript,
  destroyScript,
  EXTRA_STEPS,
  nodeStateScript,
  parseLabState,
  parseNodeState,
  powerScript,
  snapshotOpScript,
  stateScript,
  validateStepExtras,
} from './lab-ops.mjs';

export const PROVISION_STEPS = ['preflight', 'create', 'verify', 'snapshot', ...EXTRA_STEPS];

export const LAB_USER = 'ubuntu';
/** The login on the lab nodes: fixed on VMs this app creates, chosen by the user on their own machines. */
export const labUserOf = (c) => c?.labUser || c?.course?.os?.user || LAB_USER;
export const LAB_USER_RE = /^[a-z_][a-z0-9_-]{0,31}$/;
const OCTET = '(25[0-5]|2[0-4]\\d|1\\d\\d|[1-9]?\\d)';
export const IPV4_RE = new RegExp(`^${OCTET}(\\.${OCTET}){3}$`);
const STORAGE_RE = /^[A-Za-z][A-Za-z0-9_.-]{0,39}$/;
const BRIDGE_RE = /^[A-Za-z][A-Za-z0-9_.]{0,14}$/;

const ipToInt = (ip) => ip.split('.').reduce((n, o) => n * 256 + Number(o), 0);

/** Reads a form value as a trimmed string; anything that is not a string or number counts as empty. */
export const fieldReader = (raw) => (k) =>
  typeof raw?.[k] === 'string' || typeof raw?.[k] === 'number' ? String(raw[k]).trim() : '';

export function dupes(c, errors, keys, message) {
  const seen = new Map();
  for (const k of keys) {
    if (errors[k]) continue;
    if (seen.has(c[k])) errors[k] = message;
    seen.set(c[k], k);
  }
}

/**
 * The three node addresses and, when the platform configures the VMs' network (`withGateway`),
 * the gateway, DNS server and netmask length they must fit.
 */
export function validateNetwork(str, c, errors, { withGateway = true } = {}) {
  for (const k of [...(withGateway ? ['gateway', 'dns'] : []), 'ipCp1', 'ipW1', 'ipW2']) {
    c[k] = str(k);
    if (!IPV4_RE.test(c[k])) errors[k] = 'Not an IPv4 address.';
  }
  dupes(c, errors, ['ipCp1', 'ipW1', 'ipW2'], 'Each VM needs its own address.');
  if (!withGateway) return;

  c.prefix = str('prefix');
  const prefix = Number(c.prefix);
  if (!/^\d{1,2}$/.test(c.prefix) || prefix < 8 || prefix > 30) errors.prefix = 'Use a number from 8 to 30.';
  if (!errors.prefix && !errors.gateway) {
    const size = 2 ** (32 - prefix);
    const net = Math.floor(ipToInt(c.gateway) / size);
    for (const k of ['ipCp1', 'ipW1', 'ipW2']) {
      if (errors[k]) continue;
      const n = ipToInt(c[k]);
      if (Math.floor(n / size) !== net) errors[k] = `Not in the same /${prefix} network as the gateway.`;
      else if (c[k] === c.gateway) errors[k] = 'This is the gateway address.';
      else if (n % size === 0 || n % size === size - 1) errors[k] = 'Network and broadcast addresses cannot be used.';
    }
  }
}

/**
 * Returns { ok, errors: { field: message }, config } with every value normalised to a safe string.
 * The config carries the course (from courses.mjs), whose names the remote scripts use.
 */
export function validateProvisionConfig(raw, course) {
  const errors = {};
  const c = { course, platform: 'proxmox' };
  const str = fieldReader(raw);

  c.proxmoxHost = str('proxmoxHost');
  if (!validateHost(c.proxmoxHost)) errors.proxmoxHost = 'Use root@address, for example root@192.168.1.10.';

  c.storage = str('storage');
  if (!STORAGE_RE.test(c.storage)) errors.storage = 'Not a valid storage name.';
  c.bridge = str('bridge');
  if (!BRIDGE_RE.test(c.bridge)) errors.bridge = 'Not a valid bridge name.';

  validateNetwork(str, c, errors);

  for (const k of ['idTemplate', 'idCp1', 'idW1', 'idW2']) {
    c[k] = str(k);
    const n = Number(c[k]);
    if (!/^\d{3,9}$/.test(c[k]) || n < 100) errors[k] = 'Use a VM id of 100 or higher.';
  }

  dupes(c, errors, ['idTemplate', 'idCp1', 'idW1', 'idW2'], 'Each VM needs its own id.');

  return { ok: Object.keys(errors).length === 0, errors, config: c };
}

/** Shell assignments for a validated config. Also the contents of lab.conf on the Proxmox host. */
export function confLines(c) {
  return [
    `STORAGE='${c.storage}'`,
    `BRIDGE='${c.bridge}'`,
    `GATEWAY='${c.gateway}'`,
    `DNS='${c.dns}'`,
    `PREFIX='${c.prefix}'`,
    `IP_CP1='${c.ipCp1}'`,
    `IP_W1='${c.ipW1}'`,
    `IP_W2='${c.ipW2}'`,
    `ID_TEMPLATE=${c.idTemplate}`,
    `ID_CP1=${c.idCp1}`,
    `ID_W1=${c.idW1}`,
    `ID_W2=${c.idW2}`,
    `LAB_USER='${labUserOf(c)}'`,
    `PUBKEY_FILE='${c.course.pveDir}/my-pc.pub'`,
    '',
  ].join('\n');
}

/**
 * Extra ssh arguments that make every lab connection use a lab-only key when one exists (a key
 * kept only for the lab, for PCs whose everyday key is locked by a passphrase). `keys` is the
 * course's sshKeys, tried in order: a course that can share another course's cluster lists that
 * course's key after its own. Without any of them ssh falls back to the user's default keys.
 */
export function identityArgs(keys, home = homedir()) {
  for (const name of keys) {
    const key = join(home, '.ssh', name);
    if (existsSync(key) && existsSync(`${key}.pub`)) return ['-i', key, '-o', 'IdentitiesOnly=yes'];
  }
  return [];
}

export function findPublicKey(keys, home = homedir()) {
  for (const name of [...keys.map((n) => `${n}.pub`), 'id_ed25519.pub', 'id_ecdsa.pub', 'id_rsa.pub']) {
    const file = join(home, '.ssh', name);
    if (!existsSync(file)) continue;
    const line = readFileSync(file, 'utf8').split(/\r?\n/).find((l) => l.trim());
    if (line && /^(ssh-|ecdsa-|sk-)[A-Za-z0-9@.-]+ [A-Za-z0-9+/=]+( [^\n']*)?$/.test(line.trim())) {
      return { file, name, key: line.trim() };
    }
  }
  return null;
}

function heredoc(target, content) {
  const body = content.replace(/\r\n/g, '\n').replace(/\n?$/, '\n');
  let tag;
  do tag = `LAB_EOF_${randomBytes(6).toString('hex')}`;
  while (body.includes(tag));
  return `cat > ${target} <<'${tag}'\n${body}${tag}\n`;
}

export function preflightScript(c) {
  return `${confLines(c)}
set -u
fail=0
ok()   { echo "  ok    $*"; }
warn() { echo "  warn  $*"; }
bad()  { echo "  FAIL  $*"; fail=1; }

echo "Checking $(hostname) ..."
if [ "$(id -u)" -eq 0 ]; then ok "logged in as root"; else bad "not root: connect as root@host"; fi
if ! command -v qm >/dev/null 2>&1; then
  bad "qm not found: this is not a Proxmox VE host"
  exit 1
fi
ok "$(pveversion 2>/dev/null | head -n1)"

stores="$(pvesm status --content images 2>/dev/null | awk 'NR>1 {print $1}' | tr '\\n' ' ')"
case " $stores " in
  *" $STORAGE "*) ok "storage $STORAGE holds VM disks" ;;
  *) bad "storage $STORAGE cannot hold VM disks. Available: \${stores:-none}" ;;
esac

if [ -d "/sys/class/net/$BRIDGE" ]; then ok "bridge $BRIDGE exists"
else bad "bridge $BRIDGE not found. Available: $(ls /sys/class/net | grep '^vmbr' | tr '\\n' ' ')"; fi

# The VMs sit on the bridge's network, so every address must belong to it. Without this an
# address from the wrong network passes every other check and the VMs come up unreachable.
ip2int() { local IFS=.; set -- $1; echo $(( ($1 << 24) + ($2 << 16) + ($3 << 8) + $4 )); }
brnet="$(ip -4 -o addr show dev "$BRIDGE" 2>/dev/null | awk '{print $4}' | head -n1)"
hostgw="$(ip -4 route show default 2>/dev/null | awk '{print $3}' | head -n1)"
if [ -n "$brnet" ]; then
  bpre="\${brnet#*/}"
  mask=$(( (0xFFFFFFFF << (32 - bpre)) & 0xFFFFFFFF ))
  want=$(( $(ip2int "\${brnet%/*}") & mask ))
  for pair in "gateway:$GATEWAY" "cp1:$IP_CP1" "w1:$IP_W1" "w2:$IP_W2"; do
    what="\${pair%%:*}"; addr="\${pair#*:}"
    if [ $(( $(ip2int "$addr") & mask )) -eq "$want" ]; then ok "$what $addr is on the network of $BRIDGE ($brnet)"
    else bad "$what $addr is not on the network of $BRIDGE ($brnet): the VMs would be unreachable. This host's own gateway is \${hostgw:-unknown}"; fi
  done
  if [ "$PREFIX" != "$bpre" ]; then warn "netmask length is $PREFIX in the form but $bpre on $BRIDGE"; fi
else
  warn "$BRIDGE has no IPv4 address, so the addresses could not be checked against its network"
fi

if ping -c1 -W1 "$GATEWAY" >/dev/null 2>&1; then ok "gateway $GATEWAY answers"
else warn "gateway $GATEWAY does not answer ping (fine if it blocks ping)"; fi

free_mb="$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)"
if [ "$free_mb" -ge 12288 ]; then ok "$free_mb MB memory available (lab uses 12288)"
else warn "$free_mb MB memory available; the three VMs use 12288 MB"; fi

vm_name() { qm config "$1" 2>/dev/null | sed -n 's/^name: //p'; }

if qm status "$ID_TEMPLATE" >/dev/null 2>&1; then
  if [ "$(vm_name "$ID_TEMPLATE")" = "${c.course.templateName}" ]; then ok "template $ID_TEMPLATE exists and will be reused"
  else bad "id $ID_TEMPLATE belongs to another VM ($(vm_name "$ID_TEMPLATE")), not to ${c.course.templateName}: pick a free template id, or remove that VM if it is the template of this lab for another system"; fi
else ok "template id $ID_TEMPLATE is free"; fi

existing=""
for spec in "$ID_CP1:cp1:$IP_CP1" "$ID_W1:w1:$IP_W1" "$ID_W2:w2:$IP_W2"; do
  id="\${spec%%:*}"; rest="\${spec#*:}"; name="\${rest%%:*}"; ip="\${rest#*:}"
  if qm status "$id" >/dev/null 2>&1; then
    if [ "$(vm_name "$id")" = "$name" ]; then
      existing="$existing $id"
      if qm config "$id" 2>/dev/null | grep -q '^lock: '; then
        bad "VM $id ($name) is locked, probably left by an interrupted run: remove it with Remove lab VMs on this page"
      elif qm status "$id" 2>/dev/null | grep -q running; then
        warn "VM $id ($name) already exists: it is kept, not recreated (only its lab ssh key and host names are refreshed)"
      else
        bad "VM $id ($name) exists but is stopped: start it (qm start $id) or remove it (qm destroy $id)"
      fi
    else
      bad "id $id belongs to another VM ($(vm_name "$id")): pick a free id for $name"
    fi
  else
    ok "id $id is free for $name"
    if ping -c1 -W1 "$ip" >/dev/null 2>&1; then bad "$ip already answers ping: pick a free address for $name"
    else ok "$ip looks free"; fi
  fi
done

if [ "$fail" -eq 0 ]; then echo "Ready to create the lab."; else echo "Fix the FAIL lines above, then check again."; fi
exit "$fail"
`;
}

export function createScript(c, files) {
  return `set -euo pipefail
mkdir -p ${c.course.pveDir}
cd ${c.course.pveDir}
if [ -f create.pid ] && [ ! -f create.exit ] && kill -0 "$(cat create.pid)" 2>/dev/null; then
  echo "create-lab.sh is already running on this host; showing its output."
else
${heredoc('my-pc.pub', files.pubkey)}${heredoc('lab.conf', confLines(c))}${heredoc('create-lab.sh', files.createLab)}${heredoc('snap.sh', files.snap)}
  chmod +x create-lab.sh snap.sh
  rm -f create.exit
  : > create.log
  nohup setsid bash -c 'bash create-lab.sh; echo $? > create.exit' >>create.log 2>&1 </dev/null &
  echo $! > create.pid
  echo "Started create-lab.sh on $(hostname). It keeps running there even if this page is closed."
fi
tail -n +1 --pid="$(cat create.pid)" -f create.log
if [ -f create.exit ]; then exit "$(cat create.exit)"; fi
exit 1
`;
}

export const VERIFY_SCRIPT = `set -e
echo "cp1 answers as: $(hostname)"
for n in w1 w2; do
  echo "$n answers as: $(ssh -n -o BatchMode=yes -o ConnectTimeout=8 "$n" hostname)"
done
echo "All three nodes are reachable, and cp1 can ssh to both workers."
`;

export function snapshotScript(c) {
  return `set -euo pipefail
cd ${c.course.pveDir}
if qm listsnapshot ${c.idCp1} 2>/dev/null | grep -w fresh-vms >/dev/null; then
  echo "Snapshot fresh-vms already exists; keeping it."
else
  ./snap.sh save fresh-vms
  echo "Snapshot fresh-vms saved."
fi
`;
}

const SSH_OPTS = [
  '-o', 'BatchMode=yes',
  '-o', 'ConnectTimeout=8',
  '-o', 'StrictHostKeyChecking=accept-new',
  '-o', 'ServerAliveInterval=15',
];

/** The same for a host reached with a password instead of a key. */
export function passwordHint(stderr, target) {
  if (/Permission denied/i.test(stderr)) return `
${target} did not accept the password. Enter it again in Lab setup.
`;
  return sshHint(stderr, target);
}

/** Extra guidance for failures the raw ssh message does not explain. */
export function sshHint(stderr, target, pubkeyFile, labKey = 'lab_key') {
  const ip = target.includes('@') ? target.split('@')[1] : target;
  if (/REMOTE HOST IDENTIFICATION HAS CHANGED|Host key verification failed/i.test(stderr)) {
    return `\nThis PC remembers a different machine at ${ip} (normal after VMs are recreated). Forget the old one in PowerShell, then try again:\n  ssh-keygen -R ${ip}\n`;
  }
  if (/Permission denied/i.test(stderr)) {
    const pub = pubkeyFile ?? '$env:USERPROFILE\\.ssh\\id_ed25519.pub';
    return `\n${target} did not accept this PC's ssh key. Install it once from PowerShell (asks for that machine's password), then try again:\n  Get-Content "${pub}" | ssh -o PubkeyAuthentication=no ${target} "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys"\nIf it still fails afterwards and your key has a passphrase, ssh cannot unlock it here: make a lab-only key with\n  ssh-keygen -t ed25519 -N '""' -f "$env:USERPROFILE\\.ssh\\${labKey}"\nand install that one the same way (use ${labKey}.pub in the command above).\n`;
  }
  if (/timed out|No route to host|Connection refused|Could not resolve/i.test(stderr)) {
    return `\nCould not reach ${ip}. Check the address and that the machine is on.\n`;
  }
  return '';
}

const ASKPASS = join(dirname(fileURLToPath(import.meta.url)), 'ssh-askpass.cjs').replace(/\\/g, '/');

/**
 * How ssh logs in: with this PC's key (the default), or with a password. ssh cannot be handed a
 * password directly, so it is told to ask for it by running node with scripts/ssh-askpass.cjs
 * loaded; the password travels there in the child's environment only, never on a command line.
 */
export function sshLogin(keys, password) {
  if (!password) return { args: [...identityArgs(keys), ...SSH_OPTS], env: process.env };
  return {
    args: [
      ...SSH_OPTS.filter((o, i, all) => o !== 'BatchMode=yes' && all[i + 1] !== 'BatchMode=yes'),
      '-o', 'PubkeyAuthentication=no',
      '-o', 'PreferredAuthentications=password,keyboard-interactive',
      '-o', 'NumberOfPasswordPrompts=1',
    ],
    env: {
      ...process.env,
      SSH_ASKPASS: process.execPath,
      SSH_ASKPASS_REQUIRE: 'force',
      NODE_OPTIONS: `--require "${ASKPASS}"`,
      LAB_ASKPASS: '1',
      LAB_SSH_PASSWORD: password,
    },
  };
}

/**
 * Sends `script` on stdin to a shell on `target`. `password` switches from key login to password
 * login; `shell` is the remote command that reads the script (ESXi has no bash).
 */
export function runSshScript(keys, target, script, onChunk, signal, timeoutMs, { password = '', shell = 'bash -s' } = {}) {
  return new Promise((resolvePromise) => {
    let stdout = '';
    let stderr = '';
    let settled = false;
    const login = sshLogin(keys, password);
    const child = spawn('ssh', [...login.args, target, shell], { shell: false, stdio: ['pipe', 'pipe', 'pipe'], env: login.env });

    const finish = (code) => {
      if (settled) return;
      settled = true;
      clearTimeout(timeout);
      signal?.removeEventListener('abort', onAbort);
      resolvePromise({ ok: code === 0, exitCode: code ?? 1, stdout, stderr });
    };
    const timeout = setTimeout(() => {
      child.kill();
      const msg = `\nTimed out after ${Math.round(timeoutMs / 60000)} minutes.\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      finish(124);
    }, timeoutMs);
    const onAbort = () => {
      child.kill();
      finish(130);
    };
    signal?.addEventListener('abort', onAbort, { once: true });

    child.stdin.on('error', () => {});
    child.stdin.end(script.replace(/\r\n/g, '\n'));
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
      const msg = `ssh error: ${err.message}\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      finish(1);
    });
    child.on('close', (code) => finish(code ?? 1));
  });
}

export async function runProvisionStep(course, step, rawConfig, onChunk, signal, extras, secrets) {
  if (!PROVISION_STEPS.includes(step)) throw new Error(`Unsupported step: ${step}`);
  const extrasError = validateStepExtras(step, extras);
  if (extrasError) throw new Error(extrasError);
  const { ok, config: c } = validateProvisionConfig(rawConfig, course);
  if (!ok) throw new Error('Invalid lab settings.');
  const keys = course.sshKeys;
  // Only the Proxmox host can be reached with a password; the nodes always take this PC's key.
  const hostLogin = { password: secrets?.password || '' };

  const pub = findPublicKey(keys);
  if (!pub) {
    const msg =
      'No ssh public key found on this PC. Create one in PowerShell (accept the defaults), then try again:\n  ssh-keygen -t ed25519\n';
    onChunk?.('stderr', msg);
    return { ok: false, exitCode: 1, stdout: '', stderr: msg };
  }

  let target = c.proxmoxHost;
  let script;
  let timeoutMs = 120_000;
  if (step === 'preflight') {
    script = preflightScript(c);
  } else if (step === 'create') {
    const lab = renderCoreLab(course);
    script = createScript(c, {
      pubkey: pub.key,
      createLab: lab.get('proxmox/create-lab.sh'),
      snap: lab.get('proxmox/snap.sh'),
    });
    timeoutMs = 45 * 60_000;
  } else if (step === 'verify') {
    target = `${labUserOf(c)}@${c.ipCp1}`;
    script = VERIFY_SCRIPT;
  } else if (step === 'snapshot') {
    script = snapshotScript(c);
    timeoutMs = 10 * 60_000;
  } else if (step === 'create-attach') {
    script = createAttachScript(course);
    timeoutMs = 45 * 60_000;
  } else if (step === 'destroy') {
    script = destroyScript(c, extras.targets);
    timeoutMs = 10 * 60_000;
  } else if (step === 'power-on' || step === 'power-off') {
    script = powerScript(c, step === 'power-on' ? 'on' : 'off');
    timeoutMs = 5 * 60_000;
  } else {
    script = snapshotOpScript(c, step.slice('snap-'.length), extras.name);
    timeoutMs = 15 * 60_000;
  }

  const onHost = target === c.proxmoxHost;
  const result = await runSshScript(keys, target, script, onChunk, signal, timeoutMs, onHost ? hostLogin : undefined);
  if (!result.ok && result.exitCode !== 130) {
    const hint = onHost && hostLogin.password ? passwordHint(result.stderr, target) : sshHint(result.stderr, target, pub.file, keys[0]);
    if (hint) {
      result.stderr += hint;
      onChunk?.('stderr', hint);
    }
  }
  if (step === 'power-on' && result.ok) return waitForCluster(c, pub, onChunk, signal);
  return result;
}

/** Messages ssh prints while a machine is still booting; the wait retries quietly on these. */
export const BOOTING_RE =
  /connect to host|timed out|Connection refused|No route to host|Network is unreachable|Connection reset|Connection closed by|closed by remote host|kex_exchange_identification|System is booting up/i;

/**
 * After the VMs start, logs in to cp1 (retrying while it boots) and waits there until every
 * node is Ready. Any other ssh failure, such as a refused key, ends the wait at once.
 */
export async function waitForCluster(c, pub, onChunk, signal, { deadlineMs = 8 * 60_000, retryMs = 5_000 } = {}) {
  const target = `${labUserOf(c)}@${c.ipCp1}`;
  const deadline = Date.now() + deadlineMs;
  onChunk?.('stdout', `\nWaiting for ${target} to boot${c.course.kubernetes === false ? '' : ' and the cluster to come up'} ...\n`);
  for (;;) {
    let errText = '';
    const res = await runSshScript(
      c.course.sshKeys,
      target,
      clusterWaitScript(c.course),
      (stream, text) => (stream === 'stderr' ? (errText += text) : onChunk?.(stream, text)),
      signal,
      6 * 60_000,
    );
    if (res.exitCode === 130) return res;
    const booting = res.exitCode === 255 && BOOTING_RE.test(errText);
    if (!booting || Date.now() > deadline) {
      if (errText) onChunk?.('stderr', errText);
      const hint = booting
        ? `\n${target} did not answer within ${Math.round(deadlineMs / 60000)} minutes of starting. Check its console.\n`
        : sshHint(errText, target, pub.file, c.course.sshKeys[0]);
      if (hint) onChunk?.('stderr', hint);
      return { ...res, stderr: errText + hint };
    }
    await new Promise((resolve) => {
      const t = setTimeout(resolve, retryMs);
      signal?.addEventListener('abort', () => (clearTimeout(t), resolve()), { once: true });
    });
    if (signal?.aborted) return { ok: false, exitCode: 130, stdout: '', stderr: '' };
  }
}

/**
 * Read-only. Asks the Proxmox host (and cp1, when it is running) what exists right now.
 * Facts that could not be read are reported as unknown, never as absent.
 */
export async function getLabState(course, rawConfig, signal, secrets) {
  const { ok, errors, config: c } = validateProvisionConfig(rawConfig, course);
  if (!ok) return { reachable: false, error: 'Some settings need fixing.', fields: errors };
  const keys = course.sshKeys;
  const pub = findPublicKey(keys);

  const password = secrets?.password || '';
  const host = await runSshScript(keys, c.proxmoxHost, stateScript(c), undefined, signal, 40_000, { password });
  if (!host.ok) {
    const err =
      (host.stderr.trim() || `ssh exited with code ${host.exitCode}`) +
      (password ? passwordHint(host.stderr, c.proxmoxHost) : sshHint(host.stderr, c.proxmoxHost, pub?.file, keys[0]));
    return { reachable: false, error: err };
  }
  const state = { reachable: true, ...parseLabState(host.stdout, c), nodes: null, nodesError: '', raw: host.stdout };
  if (!state.qm) return { reachable: false, error: `${state.host || c.proxmoxHost} is not a Proxmox VE host (qm not found).` };

  if (state.vms.cp1.status === 'running') {
    const target = `${labUserOf(c)}@${c.ipCp1}`;
    const node = await runSshScript(keys, target, nodeStateScript(course), undefined, signal, 30_000);
    if (node.ok) state.nodes = parseNodeState(node.stdout);
    else state.nodesError = (node.stderr.trim() || `ssh exited with code ${node.exitCode}`) + sshHint(node.stderr, target, pub?.file, keys[0]);
  }
  return state;
}
