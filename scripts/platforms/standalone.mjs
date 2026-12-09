// Standalone: three machines the user made themselves, anywhere. The app only knows their
// addresses and login, so it can prepare and use them but cannot create, power or snapshot them.
import { VM_KEYS } from '../lab-ops.mjs';
import { fieldReader, findPublicKey, LAB_USER_RE, runSshScript, sshHint, validateNetwork } from '../lab-provision.mjs';
import { blankVms, ipOf, jobKey, jobState, nodeTarget, prepareNodes, readNodes, runDriverStep, waitForSsh } from './common.mjs';

export const meta = {
  id: 'standalone',
  label: 'My own machines',
  host: 'your machines',
  intro:
    'For three Ubuntu 24.04 machines you made yourself, on any hypervisor, cloud or hardware. Each needs 2 CPUs and 4 GB memory, a fixed address, a user with sudo without a password, and this PC\'s ssh key in that user\'s authorized_keys. The app gives them their names and shared key; it cannot start, stop, snapshot or remove them.',
  fields: [
    { key: 'ipCp1', label: 'cp1 address' },
    { key: 'ipW1', label: 'w1 address' },
    { key: 'ipW2', label: 'w2 address' },
    { key: 'labUser', label: 'Login on the machines', def: 'ubuntu' },
  ],
  required: [],
  secret: null,
  steps: ['check', 'create', 'connect'],
  caps: { create: false, destroy: false, power: false, snapshots: false, template: false },
};

export function validate(raw, course) {
  const errors = {};
  const c = { course, platform: 'standalone' };
  const str = fieldReader(raw);
  validateNetwork(str, c, errors, { withGateway: false });
  c.labUser = str('labUser') || course.os.user;
  if (!LAB_USER_RE.test(c.labUser)) errors.labUser = 'Not a valid Linux user name.';
  return { ok: Object.keys(errors).length === 0, errors, config: c };
}

const PROBE = `echo "NAME $(hostname)"
if sudo -n true 2>/dev/null; then echo "SUDO yes"; else echo "SUDO no"; fi
`;

export async function getState(course, c, signal) {
  const keys = course.sshKeys;
  const vms = blankVms({ cp1: c.ipCp1, w1: c.ipW1, w2: c.ipW2 }, false);
  const answers = await Promise.all(
    VM_KEYS.map((key) => runSshScript(keys, nodeTarget(c, key), PROBE, undefined, signal, 20_000)),
  );
  let firstError = '';
  VM_KEYS.forEach((key, i) => {
    const res = answers[i];
    const vm = vms[key];
    if (res.ok) {
      vm.status = 'running';
      vm.name = /^NAME (\S+)/m.exec(res.stdout)?.[1] ?? '';
      if (/^SUDO no/m.test(res.stdout)) vm.detail = 'its user cannot use sudo without a password';
    } else {
      vm.detail = `${ipOf(c, key)} did not answer on ssh`;
      firstError ||=
        (res.stderr.trim() || `ssh exited with code ${res.exitCode}`) +
        sshHint(res.stderr, nodeTarget(c, key), findPublicKey(keys)?.file, keys[0]);
    }
  });
  if (VM_KEYS.every((k) => vms[k].status !== 'running')) {
    return { reachable: false, error: firstError || 'None of the three machines answered on ssh.' };
  }
  const state = {
    reachable: true,
    host: 'your machines',
    vms,
    snapshots: [],
    create: jobState(jobKey(course, c.platform)),
    confMismatch: false,
    hostConf: null,
    nodes: null,
    nodesError: firstError,
    raw: answers.map((a, i) => `${VM_KEYS[i]}: ${a.stdout}${a.stderr}`).join('\n'),
  };
  if (vms.cp1.status === 'running') {
    const read = await readNodes(course, c, signal);
    state.nodes = read.nodes;
    state.nodesError = read.nodesError || firstError;
  }
  return state;
}

/** Read-only, runs on one machine: is it fit to be a lab node? */
export const preflightNodeScript = (key, course) => `set -u
fail=0
ok()   { echo "  ok    $*"; }
warn() { echo "  warn  $*"; }
bad()  { echo "  FAIL  $*"; fail=1; }
if sudo -n true 2>/dev/null; then ok "$(whoami) can use sudo without a password"
else bad "$(whoami) cannot use sudo without a password. Add a file in /etc/sudoers.d with: $(whoami) ALL=(ALL) NOPASSWD:ALL"; fi
. /etc/os-release 2>/dev/null || true
family=no
case " \${ID:-} \${ID_LIKE:-} " in *" ${course.os.id} "*) family=yes ;; esac
case "\${VERSION_ID:-}" in ${course.os.version}|${course.os.version}.*) ;; *) family=no ;; esac
if [ "$family" = yes ]; then ok "\${PRETTY_NAME:-${course.os.name}}"
else warn "\${PRETTY_NAME:-unknown system}: the lab is written for ${course.os.family ?? course.os.name}, other systems may not work"; fi${
  course.extraDisks.length
    ? `\ndisks="$(lsblk -dn -o TYPE 2>/dev/null | grep -c disk)"\nif [ "$disks" -ge ${course.extraDisks.length + 1} ]; then ok "$disks disks"; else bad "$disks disk(s): this course needs ${course.extraDisks.length} empty extra disk(s) of about ${course.extraDisks.join(" and ")} GB on every machine for its storage tasks"; fi`
    : ''
}
if [ "$(uname -m)" = x86_64 ]; then ok "x86_64"; else warn "$(uname -m): the lab is only tried on x86_64"; fi
cpus="$(nproc 2>/dev/null || echo 0)"
if [ "$cpus" -ge 2 ]; then ok "$cpus CPUs"; else bad "$cpus CPU: the lab needs at least 2"; fi
mem="$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)"
if [ "$mem" -ge 3500 ]; then ok "$mem MB memory"; else warn "$mem MB memory: 4096 is what the lab is sized for"; fi
free="$(df -Pm / | awk 'NR==2 {print $4}')"
if [ "$free" -ge 10000 ]; then ok "$free MB free on /"; else warn "$free MB free on /: the lab is sized for a 30 GB disk"; fi
if [ "$(hostname)" = ${key} ]; then ok "is called ${key}"
elif [ -e /etc/kubernetes/kubelet.conf ]; then warn "is called $(hostname), not ${key}, and already runs Kubernetes, so it will keep that name. Tasks that name the node ${key} will not match it"
else ok "is called $(hostname); the next step renames it to ${key}"; fi
exit "$fail"
`;

async function preflight({ course, c, out, signal, pub }) {
  let fail = false;
  for (const key of VM_KEYS) {
    const target = nodeTarget(c, key);
    out.line(`Checking ${key} at ${target} ...`);
    const res = await runSshScript(course.sshKeys, target, preflightNodeScript(key, course), out.pipe, signal, 30_000);
    if (res.exitCode === 130) return out.done(false, 130);
    if (!res.ok) {
      fail = true;
      // Exit 1 with FAIL lines is the script's own verdict; anything else is ssh not getting in.
      if (!/^ {2}FAIL /m.test(res.stdout)) {
        out.line(`  FAIL  could not log in to ${target}`);
        const hint = sshHint(res.stderr, target, pub.file, course.sshKeys[0]);
        if (hint) out.err(hint);
      }
    }
  }
  out.line(fail ? 'Fix the FAIL lines above, then check again.' : 'Ready to prepare the machines.');
  return out.done(!fail);
}

/** "Create" here means: wait for the machines and give them their names and shared key. */
async function create({ c, out, signal }) {
  for (const key of VM_KEYS) out.line(`VM ${ipOf(c, key)} (${key}) exists, leaving it alone.`);
  const stopped = await waitForSsh(c, out, signal, { tries: 5 });
  if (stopped) return stopped;
  return prepareNodes(c, out, signal);
}

export const driver = { meta, preflight, create };

export function runStep(course, step, c, onChunk, signal, extras, secrets) {
  return runDriverStep(driver, course, step, c, onChunk, signal, extras, secrets);
}
