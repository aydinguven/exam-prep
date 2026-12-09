// Pure builders and parsers for the lab's host-side operations: reading what exists on the
// Proxmox host, removing lab VMs, and snapshots. Nothing here runs a command; lab-provision.mjs
// does that. Every function expects a config that validateProvisionConfig has already accepted;
// its `course` (from courses.mjs) supplies the names that differ per course.

export const VM_KEYS = ['cp1', 'w1', 'w2'];
export const REMOVE_TARGETS = ['cp1', 'w1', 'w2', 'template'];
export const REMOVE_PHRASE = 'remove lab';
export const SNAPSHOT_NAME_RE = /^[A-Za-z][A-Za-z0-9_-]{0,39}$/;
export const EXTRA_STEPS = ['create-attach', 'destroy', 'snap-save', 'snap-restore', 'snap-delete', 'power-on', 'power-off'];

const guideLabel = (course, id) => course.guides.find((g) => g.id === id)?.label ?? id;
const idOf = (c, key) => ({ template: c.idTemplate, cp1: c.idCp1, w1: c.idW1, w2: c.idW2 })[key];
const ipOf = (c, key) => ({ cp1: c.ipCp1, w1: c.ipW1, w2: c.ipW2 })[key];
const nameOf = (c, key) => (key === 'template' ? c.course.templateName : key);

/** Returns an error message, or null when the extra arguments of a step are acceptable. */
export function validateStepExtras(step, extras) {
  if (step === 'destroy') {
    const t = extras?.targets;
    if (!Array.isArray(t) || t.length === 0 || t.some((k) => !REMOVE_TARGETS.includes(k))) {
      return 'Choose which lab VMs to remove.';
    }
    if (new Set(t).size !== t.length) return 'Choose each VM once.';
    if (extras?.confirm !== REMOVE_PHRASE) return `Type "${REMOVE_PHRASE}" to confirm.`;
  }
  if (step.startsWith('snap-')) {
    if (typeof extras?.name !== 'string' || !SNAPSHOT_NAME_RE.test(extras.name)) {
      return 'Snapshot names: letters, digits, - and _, starting with a letter.';
    }
    if (extras.name === 'current') return '"current" is reserved by Proxmox.';
    if (step === 'snap-restore' && extras?.confirm !== extras.name) return 'Confirm the restore first.';
  }
  return null;
}

/** Read-only. Prints one line per fact; always exits 0 when it ran, so an ssh failure stays distinguishable. */
export function stateScript(c) {
  const specs = ['template', ...VM_KEYS].map((k) => `"${k}:${idOf(c, k)}"`).join(' ');
  return `set -u
echo "HOST $(hostname)"
if ! command -v qm >/dev/null 2>&1; then echo "NOQM"; exit 0; fi
node="$(hostname -s)"
for spec in ${specs}; do
  key="\${spec%%:*}"; id="\${spec#*:}"
  if ! qm status "$id" >/dev/null 2>&1; then echo "VM $key $id missing"; continue; fi
  st="$(qm status "$id" 2>/dev/null | awk '{print $2}')"
  conf="$(qm config "$id" 2>/dev/null)"
  name="$(printf '%s\\n' "$conf" | sed -n 's/^name: //p')"
  lock="$(printf '%s\\n' "$conf" | sed -n 's/^lock: //p')"
  ipc="$(printf '%s\\n' "$conf" | sed -n 's/^ipconfig0: //p')"
  tmpl="$(printf '%s\\n' "$conf" | sed -n 's/^template: //p')"
  echo "VM $key $id \${st:-unknown} name=\${name:--} lock=\${lock:--} ipconfig=\${ipc:--} template=\${tmpl:-0}"
  if [ "$key" != template ]; then
    if snaps="$(pvesh get "/nodes/$node/qemu/$id/snapshot" --output-format json 2>/dev/null)"; then
      echo "SNAPS $key $(printf '%s' "$snaps" | tr -d '\\n')"
    else
      echo "SNAPS $key unknown"
    fi
  fi
done
cd ${c.course.pveDir} 2>/dev/null || { echo "CREATE none"; exit 0; }
if [ -f create.exit ]; then echo "CREATE exit $(cat create.exit)"
elif [ -f create.pid ] && kill -0 "$(cat create.pid)" 2>/dev/null; then echo "CREATE running"
elif [ -f create.pid ]; then echo "CREATE interrupted"
else echo "CREATE none"; fi
if [ -f lab.conf ]; then (
  . ./lab.conf
  n=0
  for spec in "$ID_CP1:cp1" "$ID_W1:w1" "$ID_W2:w2"; do
    if [ "$(qm config "\${spec%%:*}" 2>/dev/null | sed -n 's/^name: //p')" = "\${spec#*:}" ]; then n=$((n + 1)); fi
  done
  echo "CONF $ID_TEMPLATE $ID_CP1 $ID_W1 $ID_W2 $IP_CP1 $IP_W1 $IP_W2 $n"
  echo "HOSTCONF $STORAGE $BRIDGE $GATEWAY $DNS $PREFIX"
); fi
exit 0
`;
}

/** Read-only, runs on cp1. */
export const nodeStateScript = (course) => `echo "NODE cp1 ok"
for n in w1 w2; do
  if ssh -n -o BatchMode=yes -o ConnectTimeout=4 "$n" true >/dev/null 2>&1; then echo "NODE $n ok"; else echo "NODE $n fail"; fi
done
if command -v ${course.cmd} >/dev/null 2>&1; then echo "CLI $(cat ~/${course.remoteLabDir}/.lab-hash 2>/dev/null || echo unknown)"; else echo "CLI missing"; fi
exit 0
`;

/**
 * Turns stateScript output into what the app shows. Anything the output does not prove is
 * reported as 'unknown' (or null), never as absent.
 */
export function parseLabState(stdout, c) {
  const lines = String(stdout).split(/\r?\n/);
  const find = (re) => lines.map((l) => re.exec(l)).find(Boolean);

  const hostLine = find(/^HOST (\S+)/);
  const createLine = find(/^CREATE (\S+)(?: (\S+))?/);
  let create = 'unknown';
  if (createLine) {
    if (createLine[1] === 'exit') create = createLine[2] === '0' ? 'ok' : 'failed';
    else if (['none', 'running', 'interrupted'].includes(createLine[1])) create = createLine[1];
  }
  const creating = create === 'running';

  const vms = {};
  for (const key of ['template', ...VM_KEYS]) {
    const id = idOf(c, key);
    const vm = { id, status: 'unknown', name: '', detail: '' };
    vms[key] = vm;
    const m = find(new RegExp(`^VM ${key} ${id} (\\S+)(?: name=(\\S+) lock=(\\S+) ipconfig=(\\S+) template=(\\S+))?$`));
    if (!m) continue;
    if (m[1] === 'missing') {
      vm.status = 'missing';
      continue;
    }
    const [, st, name = '-', lock = '-', ipc = '-', tmpl = '0'] = m;
    vm.name = name === '-' ? '' : name;
    if (vm.name !== nameOf(c, key)) {
      vm.status = 'foreign';
      vm.detail = `id ${id} belongs to another VM (${vm.name || 'unnamed'})`;
    } else if (lock === 'clone' || lock === 'create') {
      vm.status = creating ? 'creating' : 'incomplete';
      vm.detail = creating ? 'being cloned' : 'left half-made by an interrupted run';
    } else if (key === 'template') {
      // Until `qm template` has run, it is only a half-built VM that must not be cloned.
      if (tmpl === '1') vm.status = 'present';
      else {
        vm.status = creating ? 'creating' : 'incomplete';
        vm.detail = creating ? 'being built' : 'left half-built by an interrupted run';
      }
    } else if (ipc === '-') {
      vm.status = creating ? 'creating' : 'incomplete';
      vm.detail = creating ? 'being configured' : 'cloned, but its network settings were never applied';
    } else if (!ipc.startsWith(`ip=${ipOf(c, key)}/`)) {
      vm.status = 'mismatch';
      vm.detail = `has ${ipc.split(',')[0].replace('ip=', '')}, the form says ${ipOf(c, key)}`;
    } else if (lock !== '-') {
      vm.status = 'busy';
      vm.detail = `busy (${lock})`;
    } else if (st === 'running' || st === 'stopped') {
      vm.status = st;
    }
  }

  // Snapshots: null means "could not tell", [] means "none".
  let snapshots = [];
  const byName = new Map();
  for (const key of VM_KEYS) {
    if (!['running', 'stopped', 'busy'].includes(vms[key].status)) continue;
    const m = find(new RegExp(`^SNAPS ${key} (.*)$`));
    let list = null;
    try {
      const parsed = m && m[1] !== 'unknown' ? JSON.parse(m[1]) : null;
      if (Array.isArray(parsed)) list = parsed;
    } catch {
      // Leave as unknown.
    }
    if (!list) {
      snapshots = null;
      break;
    }
    for (const s of list) {
      if (!s || typeof s.name !== 'string' || s.name === 'current') continue;
      const entry = byName.get(s.name) ?? { name: s.name, time: 0, on: [] };
      entry.on.push(key);
      entry.time = Math.max(entry.time, Number(s.snaptime) || 0);
      byName.set(s.name, entry);
    }
  }
  if (snapshots) snapshots = [...byName.values()].sort((a, b) => a.time - b.time);

  // A lab.conf that disagrees with the form only matters while VMs it describes still exist.
  const conf = find(/^CONF (\S+) (\S+) (\S+) (\S+) (\S+) (\S+) (\S+) (\d+)$/);
  const mine = [c.idTemplate, c.idCp1, c.idW1, c.idW2, c.ipCp1, c.ipW1, c.ipW2];
  const confMismatch = Boolean(conf) && Number(conf[8]) > 0 && conf.slice(1, 8).some((v, i) => v !== mine[i]);

  // The settings the existing lab was made with, so a browser with other values can adopt them.
  const rest = find(/^HOSTCONF (\S+) (\S+) (\S+) (\S+) (\S+)$/);
  const hostConf =
    conf && rest && Number(conf[8]) > 0
      ? {
          idTemplate: conf[1],
          idCp1: conf[2],
          idW1: conf[3],
          idW2: conf[4],
          ipCp1: conf[5],
          ipW1: conf[6],
          ipW2: conf[7],
          storage: rest[1],
          bridge: rest[2],
          gateway: rest[3],
          dns: rest[4],
          prefix: rest[5],
        }
      : null;

  return {
    host: hostLine ? hostLine[1] : '',
    qm: Boolean(hostLine) && !lines.includes('NOQM'),
    vms,
    snapshots,
    create,
    confMismatch,
    hostConf,
  };
}

export function parseNodeState(stdout) {
  const lines = String(stdout).split(/\r?\n/);
  const node = (n) => {
    const l = lines.find((x) => x.startsWith(`NODE ${n} `));
    return l ? l.endsWith(' ok') : null;
  };
  const cliLine = lines.find((l) => l.startsWith('CLI '));
  const cli = cliLine ? cliLine.slice(4).trim() : null;
  return {
    w1: node('w1'),
    w2: node('w2'),
    /** true/false when known, null when the output did not say */
    cliInstalled: cli === null ? null : cli !== 'missing',
    cliHash: cli && cli !== 'missing' && cli !== 'unknown' ? cli : null,
  };
}

/**
 * Removes the chosen lab VMs. Each id's name is read again on the host right before it is
 * destroyed, and anything not named like a lab VM is skipped.
 */
export function destroyScript(c, targets) {
  const specs = targets.map((k) => `"${k}:${idOf(c, k)}:${nameOf(c, k)}"`).join(' ');
  const labVms = VM_KEYS.map((k) => `"${idOf(c, k)}:${k}"`).join(' ');
  return `set -u
if cd ${c.course.pveDir} 2>/dev/null; then
  if [ -f create.pid ] && [ ! -f create.exit ] && kill -0 "$(cat create.pid)" 2>/dev/null; then
    pid="$(cat create.pid)"
    echo "Stopping the running create-lab.sh ..."
    kill -- "-$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true
    sleep 3
  fi
  rm -f create.pid create.exit
fi
fail=0
for spec in ${specs}; do
  key="\${spec%%:*}"; rest="\${spec#*:}"; id="\${rest%%:*}"; want="\${rest#*:}"
  if ! qm status "$id" >/dev/null 2>&1; then echo "$key (VM $id): not there, nothing to remove"; continue; fi
  name="$(qm config "$id" 2>/dev/null | sed -n 's/^name: //p')"
  if [ "$name" != "$want" ]; then
    echo "SKIPPED VM $id: it is named '$name', not '$want', so it is not a lab VM"
    fail=1
    continue
  fi
  echo "Removing $key (VM $id) ..."
  qm unlock "$id" >/dev/null 2>&1 || true
  qm stop "$id" >/dev/null 2>&1 || true
  if qm destroy "$id" --purge 1; then echo "  removed"; else echo "  FAILED to remove VM $id"; fail=1; fi
done
left=0
for spec in ${labVms}; do
  if [ "$(qm config "\${spec%%:*}" 2>/dev/null | sed -n 's/^name: //p')" = "\${spec#*:}" ]; then left=1; fi
done
# With no lab VM left, the saved answers describe nothing; a new lab may use other ids and addresses.
if [ "$left" -eq 0 ]; then rm -f ${c.course.pveDir}/lab.conf; fi
if [ "$fail" -eq 0 ]; then echo "Done."; fi
exit "$fail"
`;
}

const HAS_SNAP = `has_snap() {
  qm listsnapshot "$1" 2>/dev/null | awk -v n="$2" '{ for (i = 1; i < NF; i++) if ($i ~ /->$/ && $(i + 1) == n) f = 1 } END { exit !f }'
}`;

export function snapshotOpScript(c, op, name) {
  const ids = VM_KEYS.map((k) => idOf(c, k)).join(' ');
  const head = `set -euo pipefail
NAME='${name}'
VMS="${ids}"
${HAS_SNAP}
`;
  if (op === 'save') {
    return `${head}for id in $VMS; do
  if has_snap "$id" "$NAME"; then echo "Snapshot $NAME already exists on VM $id. Delete it first or pick another name."; exit 1; fi
done
for id in $VMS; do
  echo "Snapshot $NAME of VM $id ..."
  qm snapshot "$id" "$NAME" --description "${c.course.labTag} $(date -Is)"
done
echo "Saved $NAME."
`;
  }
  if (op === 'restore') {
    return `${head}for id in $VMS; do
  if ! has_snap "$id" "$NAME"; then echo "VM $id has no snapshot $NAME. Nothing was changed."; exit 1; fi
done
for id in $VMS; do
  echo "Rolling VM $id back to $NAME ..."
  qm stop "$id" >/dev/null 2>&1 || true
  qm rollback "$id" "$NAME"
done
for id in $VMS; do qm start "$id" >/dev/null 2>&1 || true; done
echo "Restored $NAME and started the VMs. The cluster needs a minute or two before kubectl get nodes shows Ready."
`;
  }
  return `${head}for id in $VMS; do
  if has_snap "$id" "$NAME"; then
    echo "Deleting $NAME from VM $id ..."
    qm delsnapshot "$id" "$NAME"
  fi
done
echo "Deleted $NAME."
`;
}

/**
 * Starts or shuts down cp1, w1 and w2. Like destroyScript, each id's name is read on the host
 * first and a VM not named like a lab VM is left alone, so wrong ids never power off something
 * else. Shutdown asks the guest to stop cleanly and only forces it after two minutes.
 */
export function powerScript(c, op) {
  const specs = VM_KEYS.map((k) => `"${k}:${idOf(c, k)}"`).join(' ');
  const act =
    op === 'on'
      ? `  if [ "$st" = running ]; then echo "$key (VM $id) is already running"; continue; fi
  echo "Starting $key (VM $id) ..."
  if qm start "$id"; then echo "  $key started"; else echo "  FAILED to start $key (VM $id)"; fail=1; fi`
      : `  if [ "$st" = stopped ]; then echo "$key (VM $id) is already off"; continue; fi
  echo "Shutting down $key (VM $id) ..."
  ( if qm shutdown "$id" --timeout 120 --forceStop 1; then echo "  $key is off"; else echo "  FAILED to shut down $key (VM $id)"; exit 1; fi ) &
  pids="$pids $!"`;
  return `set -u
fail=0
pids=""
for spec in ${specs}; do
  key="\${spec%%:*}"; id="\${spec#*:}"
  if ! qm status "$id" >/dev/null 2>&1; then echo "$key (VM $id): not there. Check the VM ids in Lab setup."; fail=1; continue; fi
  name="$(qm config "$id" 2>/dev/null | sed -n 's/^name: //p')"
  if [ "$name" != "$key" ]; then
    echo "SKIPPED VM $id: it is named '$name', not '$key', so it is not a lab VM. Check the VM ids in Lab setup."
    fail=1
    continue
  fi
  st="$(qm status "$id" 2>/dev/null | awk '{print $2}')"
${act}
done
for p in $pids; do wait "$p" || fail=1; done
exit "$fail"
`;
}

/**
 * Runs on cp1 after the VMs start: waits until every node is Ready. Uses the lab user's
 * kubeconfig, or the admin one through sudo when the user has none. Right after a cold start the
 * API still holds the Ready saved before the shutdown, so a node only counts once its kubelet has
 * also renewed the node's lease within the last 40 seconds.
 * In a course where the user builds Kubernetes themselves (userBuildsCluster), there is no cluster
 * to wait for before kubeadm init: then cp1 answering is all there is, and the wait ends at once.
 */
export const clusterWaitScript = (course) =>
  course.kubernetes === false
    ? `echo "cp1 is up."\nexit 0\n`
    : `set -u
k() { kubectl "$@" 2>/dev/null || sudo -n kubectl --kubeconfig=/etc/kubernetes/admin.conf "$@" 2>/dev/null; }
# ADMIN_CONF and WAIT_TRIES are only changed in tests.
${
  course.userBuildsCluster
    ? `if ! command -v kubectl >/dev/null 2>&1 || [ ! -e "\${ADMIN_CONF:-/etc/kubernetes/admin.conf}" ]; then
  echo "cp1 is up. Kubernetes is not set up on it yet, so there is nothing more to wait for (see ${guideLabel(course, course.clusterGuide)})."
  exit 0
fi
`
    : ''
}last=""
for i in $(seq 1 "\${WAIT_TRIES:-60}"); do
  now="$(date +%s)"
  nodes="$(k get nodes -o jsonpath='{range .items[*]}{.metadata.name} {.status.conditions[?(@.type=="Ready")].status}{"\\n"}{end}')"
  leases="$(k -n kube-node-lease get leases -o jsonpath='{range .items[*]}{.metadata.name} {.spec.renewTime}{"\\n"}{end}')"
  total=0
  ready=0
  while read -r name st; do
    [ -n "$name" ] || continue
    total=$((total + 1))
    t="$(printf '%s\\n' "$leases" | awk -v n="$name" '$1 == n { print $2 }')"
    renewed=0
    if [ -n "$t" ]; then renewed="$(date -d "$t" +%s 2>/dev/null || echo 0)"; fi
    if [ "$st" = True ] && [ $((now - renewed)) -le 40 ]; then ready=$((ready + 1)); fi
  done <<<"$nodes"
  if [ "$total" -eq 0 ]; then msg="Waiting for the Kubernetes API ..."; else msg="Nodes Ready: $ready of $total"; fi
  if [ "$msg" != "$last" ]; then echo "$msg"; last="$msg"; fi
  if [ "$total" -gt 0 ] && [ "$ready" -eq "$total" ]; then
    echo "The cluster is ready. System Pods may need another minute to settle."
    exit 0
  fi
  sleep 5
done
echo "Not every node was Ready after 5 minutes:"
k get nodes
${
  course.userBuildsCluster
    ? `echo "The VMs are running. If the cluster build is not finished (no Pod network yet, a worker not joined), or a task broke a node or the control plane on purpose, that is expected: finish the build or the task, reset the task, or restore a snapshot."
`
    : ''
}exit 1
`;

/** Shows the output of a create run without ever starting one. */
export const createAttachScript = (course) => `set -u
cd ${course.pveDir} 2>/dev/null || { echo "No create run found on this host."; exit 1; }
[ -f create.log ] || { echo "No create run found on this host."; exit 1; }
if [ -f create.pid ] && [ ! -f create.exit ] && kill -0 "$(cat create.pid)" 2>/dev/null; then
  tail -n +1 --pid="$(cat create.pid)" -f create.log
else
  cat create.log
fi
if [ -f create.exit ]; then exit "$(cat create.exit)"; fi
echo "The run stopped before it finished."
exit 1
`;
