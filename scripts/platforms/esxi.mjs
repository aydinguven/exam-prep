// A standalone VMware ESXi host, driven over ssh as root with the host's own commands (vim-cmd,
// vmkfstools). The ESXi shell is BusyBox sh, not bash, so the scripts here are plain sh, sent on
// stdin to `sh -s`. Every value placed in a script is validated first. The lab's VMs live in one
// folder of the datastore and are found by the path of their .vmx file, which only this lab
// writes, so no other VM on the host is ever touched. Not tried against a real host: see the README.
import { validateHost } from '../lab-bridge.mjs';
import { fieldReader, findPublicKey, passwordHint, runSshScript, validateNetwork } from '../lab-provision.mjs';
import {
  blankVms,
  ipOf,
  jobKey,
  jobState,
  mergeSnapshots,
  prepareNodes,
  readNodes,
  runDriverStep,
  runLocal,
  vmName,
  VM_KEYS,
  waitForSsh,
} from './common.mjs';
import { guestinfo } from './cloudinit.mjs';
import { NETWORK_FIELDS } from './fields.mjs';

export const meta = {
  id: 'esxi',
  label: 'VMware ESXi (ssh)',
  host: 'the ESXi host',
  intro:
    'Creates the three VMs on a standalone ESXi host, from this PC over ssh as root. Turn on SSH on the host first (Host > Actions > Services). Works without vCenter and on the free licence, because it uses the host\'s own shell.',
  fields: [
    { key: 'esxiHost', label: 'ESXi host (ssh)', hint: 'root@192.168.1.20', wide: true },
    ...NETWORK_FIELDS,
    { key: 'esxiDatastore', label: 'Datastore', def: 'datastore1', advanced: true },
    { key: 'esxiNetwork', label: 'Port group', def: 'VM Network', advanced: true },
  ],
  advancedSummary: 'Datastore, port group and netmask (defaults fit most installs)',
  fieldsHint:
    'Pick three addresses your router\'s DHCP will not hand out. Without a password, this PC\'s ssh key must be in /etc/ssh/keys-root/authorized_keys on the host.',
  required: ['esxiHost'],
  secret: { label: 'Root password of the ESXi host', optional: true },
  steps: ['check', 'create', 'verify', 'connect'],
  image: 'vmdk',
  caps: { create: true, destroy: true, power: true, snapshots: true, template: true },
};

const DATASTORE_RE = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,62}$/;
// May hold spaces ("VM Network"); it is only ever written inside quotes.
const NETWORK_RE = /^[A-Za-z0-9][A-Za-z0-9 _.-]{0,62}$/;

export function validate(raw, course) {
  const errors = {};
  const c = { course, platform: 'esxi' };
  const str = fieldReader(raw);
  validateNetwork(str, c, errors);
  c.esxiHost = str('esxiHost');
  if (!validateHost(c.esxiHost)) errors.esxiHost = 'Use root@address, for example root@192.168.1.20.';
  c.esxiDatastore = str('esxiDatastore');
  if (!DATASTORE_RE.test(c.esxiDatastore)) errors.esxiDatastore = 'Not a valid datastore name.';
  c.esxiNetwork = str('esxiNetwork');
  if (!NETWORK_RE.test(c.esxiNetwork)) errors.esxiNetwork = 'Not a valid port group name.';
  return { ok: Object.keys(errors).length === 0, errors, config: c };
}

const BASE = 'base.vmdk';
const labDir = (c) => `/vmfs/volumes/${c.esxiDatastore}/${c.course.labTag}`;

/** Shell helpers every script starts with. `vmid NAME` prints the id of the lab's VM of that name, or nothing. */
const head = (c) => `DS='${c.esxiDatastore}'
LAB='${c.course.labTag}'
D="/vmfs/volumes/$DS/$LAB"
vmid() { vim-cmd vmsvc/getallvms 2>/dev/null | awk -v f="] $LAB/$1/$1.vmx " 'index($0, f) { print $1; exit }'; }
taken() { vim-cmd vmsvc/getallvms 2>/dev/null | awk -v n="$1" '$2 == n { f = 1 } END { exit !f }'; }
pstate() { vim-cmd vmsvc/power.getstate "$1" 2>/dev/null | tail -1; }
snapid() { vim-cmd vmsvc/snapshot.get "$1" 2>/dev/null | awk -v n="$2" '
  /Snapshot Name/ { sub(/^[-| ]*Snapshot Name[ ]*: /, ""); found = ($0 == n) }
  /Snapshot Id/ && found { sub(/^.*: /, ""); print; exit }'; }
`;

const specs = (c) => VM_KEYS.map((k) => `"${k}:${vmName(c.course, k)}"`).join(' ');

/** Read-only. One line per fact; always exits 0 when it ran. */
export function stateScript(c) {
  return `${head(c)}echo "HOST $(hostname)"
if ! command -v vim-cmd >/dev/null 2>&1; then echo "NOESXI"; exit 0; fi
if [ ! -d "/vmfs/volumes/$DS" ]; then echo "NODS"; exit 0; fi
if [ -f "$D/${BASE}" ]; then echo "BASE present"; else echo "BASE missing"; fi
for spec in ${specs(c)}; do
  key="\${spec%%:*}"; name="\${spec#*:}"
  id="$(vmid "$name")"
  if [ -z "$id" ]; then
    if taken "$name"; then echo "VM $key foreign"; else echo "VM $key missing"; fi
    continue
  fi
  case "$(pstate "$id")" in
    *"Powered on"*) st=on ;;
    *"Powered off"*) st=off ;;
    *) st=other ;;
  esac
  echo "VM $key $id $st"
  echo "SNAPS $key begin"
  vim-cmd vmsvc/snapshot.get "$id" 2>/dev/null || echo "SNAPS $key failed"
  echo "SNAPS $key end"
done
exit 0
`;
}

/** Snapshot names and times out of `vim-cmd vmsvc/snapshot.get`, whose lines look like `--Snapshot Name : x`. */
export function parseSnapshotList(text) {
  const list = [];
  for (const line of String(text).split(/\r?\n/)) {
    const name = /^[-| ]*Snapshot Name\s*: (.*)$/.exec(line);
    if (name) list.push({ name: name[1].trim(), time: 0 });
    const made = /^[-| ]*Snapshot Created On\s*: (.*)$/.exec(line);
    if (made && list.length) list[list.length - 1].time = Math.floor((Date.parse(made[1].trim()) || 0) / 1000);
  }
  return list;
}

export function parseState(stdout, c, create) {
  const text = String(stdout);
  const lines = text.split(/\r?\n/);
  const host = /^HOST (\S+)/m.exec(text)?.[1] ?? '';
  if (!host) return { reachable: false, error: 'The ESXi host gave no answer that could be read.', raw: text };
  if (lines.includes('NOESXI')) return { reachable: false, error: `${host} is not an ESXi host (vim-cmd not found).` };
  if (lines.includes('NODS')) return { reachable: false, error: `${host} has no datastore called ${c.esxiDatastore}.`, fields: { esxiDatastore: 'No such datastore on the host.' } };
  const creating = create === 'running';
  const vms = blankVms({ template: BASE, ...Object.fromEntries(VM_KEYS.map((k) => [k, vmName(c.course, k)])) }, true);
  if (lines.includes('BASE present')) vms.template.status = 'present';
  else if (lines.includes('BASE missing')) vms.template.status = 'missing';
  const perVm = {};
  for (const key of VM_KEYS) {
    const vm = vms[key];
    const m = new RegExp(`^VM ${key} (?:(missing|foreign)|(\\d+) (on|off|other))$`, 'm').exec(text);
    if (!m) continue;
    if (m[1] === 'missing') vm.status = 'missing';
    else if (m[1] === 'foreign') {
      vm.status = 'foreign';
      vm.detail = `a VM called ${vm.id} exists that this lab did not make`;
    } else if (m[3] === 'on') vm.status = 'running';
    else if (m[3] === 'off') vm.status = creating ? 'creating' : 'stopped';
    else {
      vm.status = 'busy';
      vm.detail = 'is neither on nor off';
    }
    if (['running', 'stopped', 'busy'].includes(vm.status)) {
      const from = lines.indexOf(`SNAPS ${key} begin`);
      const to = lines.indexOf(`SNAPS ${key} end`);
      const body = from >= 0 && to > from ? lines.slice(from + 1, to) : null;
      perVm[key] = !body || body.includes(`SNAPS ${key} failed`) ? null : parseSnapshotList(body.join('\n'));
    }
  }
  const listed = VM_KEYS.filter((k) => k in perVm);
  return {
    reachable: true,
    host,
    vms,
    snapshots: listed.some((k) => perVm[k] === null) ? null : listed.length === 3 ? mergeSnapshots(perVm) : [],
    create,
    confMismatch: false,
    hostConf: null,
    nodes: null,
    nodesError: '',
    raw: text,
  };
}

export function preflightScript(c) {
  return `${head(c)}fail=0
ok()   { echo "  ok    $*"; }
warn() { echo "  warn  $*"; }
bad()  { echo "  FAIL  $*"; fail=1; }
echo "Checking $(hostname) ..."
if ! command -v vim-cmd >/dev/null 2>&1; then bad "vim-cmd not found: this is not an ESXi host"; exit 1; fi
ok "$(vmware -v 2>/dev/null || echo ESXi)"
if [ -d "/vmfs/volumes/$DS" ]; then ok "datastore $DS exists"
else bad "datastore $DS not found. Available: $(esxcli storage filesystem list 2>/dev/null | awk 'NR > 2 && $2 != "" { printf "%s ", $2 }')"; fi
if esxcli network vswitch standard portgroup list 2>/dev/null | grep -q '^${c.esxiNetwork}  '; then ok "port group ${c.esxiNetwork} exists"
else warn "port group '${c.esxiNetwork}' was not found among the standard port groups (fine if it is a distributed one)"; fi
if [ -f "$D/${BASE}" ]; then ok "the cloud image is already there and will be reused"
elif command -v wget >/dev/null 2>&1; then ok "wget is available to download the cloud image"
else bad "wget not found on the host, so the cloud image cannot be downloaded"; fi
for spec in ${specs(c)}; do
  key="\${spec%%:*}"; name="\${spec#*:}"
  id="$(vmid "$name")"
  if [ -n "$id" ]; then
    case "$(pstate "$id")" in
      *"Powered on"*) warn "VM $name already exists: it is kept, not recreated (only its lab ssh key and host names are refreshed)" ;;
      *) bad "VM $name exists but is not running: start it or remove it with Remove lab VMs on this page" ;;
    esac
  elif taken "$name"; then bad "a VM called $name exists that this lab did not make: rename or remove it"
  elif [ -e "$D/$name" ]; then bad "the folder $D/$name is left over from an earlier VM: remove it with Remove lab VMs on this page"
  else ok "name $name is free for $key"; fi
done
for ip in ${c.ipCp1} ${c.ipW1} ${c.ipW2}; do
  if ping -c 1 "$ip" >/dev/null 2>&1; then warn "$ip answers ping (fine if it is a lab VM that already exists; otherwise pick a free address)"; fi
done
if [ "$fail" -eq 0 ]; then echo "Ready to create the lab."; else echo "Fix the FAIL lines above, then check again."; fi
exit "$fail"
`;
}

/** The .vmx of one VM. The guestinfo values hold its first-boot settings (public key only, no secret). */
export function vmxText(c, key, pubLine) {
  const name = vmName(c.course, key);
  const lines = {
    '.encoding': 'UTF-8',
    'config.version': '8',
    'virtualHW.version': '10',
    displayName: name,
    annotation: c.course.labTag,
    guestOS: 'ubuntu-64',
    firmware: 'bios',
    numvcpus: '2',
    memSize: '4096',
    'scsi0.present': 'TRUE',
    'scsi0.virtualDev': 'pvscsi',
    'scsi0:0.present': 'TRUE',
    'scsi0:0.deviceType': 'scsi-hardDisk',
    'scsi0:0.fileName': `${name}.vmdk`,
    'ethernet0.present': 'TRUE',
    'ethernet0.virtualDev': 'vmxnet3',
    'ethernet0.networkName': c.esxiNetwork,
    'ethernet0.addressType': 'generated',
    'disk.EnableUUID': 'TRUE',
    ...guestinfo(c, key, pubLine),
  };
  return Object.entries(lines).map(([k, v]) => `${k} = "${v}"\n`).join('');
}

export function createScript(c, pubLine) {
  const vmxFiles = VM_KEYS.map((key) => {
    const name = vmName(c.course, key);
    return `write_vmx_${key}() {
cat > "$D/${name}/${name}.vmx" <<'LAB_VMX_EOF'
${vmxText(c, key, pubLine)}LAB_VMX_EOF
}
`;
  }).join('');
  const url = c.course.os.images.vmdk ?? '';
  const sums = c.course.os.images.vmdkSums ?? '';
  const file = url.split('/').pop();
  return `set -eu
${head(c)}die() { echo "ERROR: $*"; exit 1; }
command -v vim-cmd >/dev/null 2>&1 || die "vim-cmd not found. This is not an ESXi host."
[ -d "/vmfs/volumes/$DS" ] || die "datastore $DS not found."
mkdir -p "$D"
${vmxFiles}
if [ ! -f "$D/${BASE}" ]; then
  echo "Downloading ${c.course.os.name} cloud image ..."
  # The host's firewall blocks outgoing web requests unless this rule is on; it is put back afterwards.
  was="$(esxcli network firewall ruleset list 2>/dev/null | awk '$1 == "httpClient" { print $2 }')"
  esxcli network firewall ruleset set -e true -r httpClient 2>/dev/null || true
  got=0
  # Download to a .part file so an interrupted download is never mistaken for the image.
  if wget -O "$D/source.vmdk.part" '${url}' && wget -O "$D/SHA256SUMS" '${sums}'; then got=1; fi
  if [ "$was" = false ]; then esxcli network firewall ruleset set -e false -r httpClient 2>/dev/null || true; fi
  [ "$got" -eq 1 ] || die "could not download the cloud image. The host needs internet access (and DNS)."
  want="$(awk '$2 == "*${file}" || $2 == "${file}" { print $1 }' "$D/SHA256SUMS")"
  have="$(sha256sum "$D/source.vmdk.part" | awk '{ print $1 }')"
  [ -n "$want" ] && [ "$want" = "$have" ] || die "the downloaded image does not match its published checksum."
  mv "$D/source.vmdk.part" "$D/source.vmdk"
  echo "Creating template ${BASE} ..."
  rm -f "$D/base-new.vmdk" "$D/base-new-flat.vmdk"
  vmkfstools -i "$D/source.vmdk" -d thin "$D/base-new.vmdk" || die "vmkfstools could not convert the cloud image."
  vmkfstools -E "$D/base-new.vmdk" "$D/${BASE}"
  rm -f "$D/source.vmdk" "$D/SHA256SUMS"
else
  echo "Template ${BASE} exists, reusing it."
fi

make_vm() {
  key="$1"; name="$2"; ip="$3"
  if [ -n "$(vmid "$name")" ]; then echo "VM $name ($key) exists, leaving it alone."; return 0; fi
  if taken "$name"; then die "a VM called $name exists that this lab did not make."; fi
  [ ! -e "$D/$name" ] || die "the folder $D/$name is left over from an earlier VM. Remove it with Remove lab VMs, then run this again."
  echo "Creating $key ($name) at $ip ..."
  mkdir "$D/$name"
  vmkfstools -i "$D/${BASE}" -d thin "$D/$name/$name.vmdk"
  vmkfstools -X 30G "$D/$name/$name.vmdk"
  "write_vmx_$key"
  id="$(vim-cmd solo/registervm "$D/$name/$name.vmx")"
  [ -n "$(vmid "$name")" ] || die "$name was not registered (vim-cmd said: $id)."
  vim-cmd vmsvc/power.on "$(vmid "$name")" >/dev/null
}
make_vm cp1 '${vmName(c.course, 'cp1')}' '${c.ipCp1}'
make_vm w1 '${vmName(c.course, 'w1')}' '${c.ipW1}'
make_vm w2 '${vmName(c.course, 'w2')}' '${c.ipW2}'
`;
}

export function powerScript(c, op) {
  const act =
    op === 'on'
      ? `  case "$st" in *"Powered on"*) echo "$key ($name) is already running"; continue ;; esac
  echo "Starting $key ($name) ..."
  if vim-cmd vmsvc/power.on "$id" >/dev/null; then echo "  $key started"; else echo "  FAILED to start $key ($name)"; fail=1; fi`
      : `  case "$st" in *"Powered off"*) echo "$key ($name) is already off"; continue ;; esac
  echo "Shutting down $key ($name) ..."
  # Ask the guest to stop cleanly; turn it off only when it has not done so after two minutes.
  vim-cmd vmsvc/power.shutdown "$id" >/dev/null 2>&1 || true
  n=0
  while [ "$n" -lt 24 ]; do
    case "$(pstate "$id")" in *"Powered off"*) break ;; esac
    sleep 5; n=$((n + 1))
  done
  case "$(pstate "$id")" in
    *"Powered off"*) ;;
    *) vim-cmd vmsvc/power.off "$id" >/dev/null 2>&1 || true ;;
  esac
  case "$(pstate "$id")" in
    *"Powered off"*) echo "  $key is off" ;;
    *) echo "  FAILED to shut down $key ($name)"; fail=1 ;;
  esac`;
  return `${head(c)}fail=0
for spec in ${specs(c)}; do
  key="\${spec%%:*}"; name="\${spec#*:}"
  id="$(vmid "$name")"
  if [ -z "$id" ]; then echo "$key ($name): not there. Check Lab setup."; fail=1; continue; fi
  st="$(pstate "$id")"
${act}
done
exit "$fail"
`;
}

export function snapshotScript(c, op, name, keep = false) {
  const start = `set -eu
${head(c)}NAME='${name}'
ids=""
for spec in ${specs(c)}; do
  id="$(vmid "\${spec#*:}")"
  if [ -z "$id" ]; then echo "\${spec%%:*} (\${spec#*:}): not there. Nothing was changed."; exit 1; fi
  ids="$ids $id"
done
`;
  if (op === 'save') {
    return `${start}have=0
for id in $ids; do if [ -n "$(snapid "$id" "$NAME")" ]; then have=$((have + 1)); fi; done
${keep ? 'if [ "$have" -eq 3 ]; then echo "Snapshot $NAME already exists; keeping it."; exit 0; fi\n' : ''}if [ "$have" -gt 0 ]; then echo "Snapshot $NAME already exists. Delete it first or pick another name."; exit 1; fi
for id in $ids; do
  echo "Snapshot $NAME of VM $id ..."
  vim-cmd vmsvc/snapshot.create "$id" "$NAME" '${c.course.labTag}' 0 0 >/dev/null
done
echo "Saved $NAME."
`;
  }
  if (op === 'restore') {
    return `${start}for id in $ids; do
  if [ -z "$(snapid "$id" "$NAME")" ]; then echo "VM $id has no snapshot $NAME. Nothing was changed."; exit 1; fi
done
for id in $ids; do
  echo "Rolling VM $id back to $NAME ..."
  vim-cmd vmsvc/snapshot.revert "$id" "$(snapid "$id" "$NAME")" 0 >/dev/null
done
for id in $ids; do
  case "$(pstate "$id")" in *"Powered on"*) ;; *) vim-cmd vmsvc/power.on "$id" >/dev/null 2>&1 || true ;; esac
done
echo "Restored $NAME and started the VMs. The cluster needs a minute or two before kubectl get nodes shows Ready."
`;
  }
  return `${start}for id in $ids; do
  sid="$(snapid "$id" "$NAME")"
  if [ -n "$sid" ]; then
    echo "Deleting $NAME from VM $id ..."
    vim-cmd vmsvc/snapshot.remove "$id" "$sid" >/dev/null
  fi
done
echo "Deleted $NAME."
`;
}

/** Removes the chosen VMs. A VM is only removed when its .vmx lies in the lab's own folder. */
export function destroyScript(c, targets) {
  const vmTargets = targets.filter((t) => t !== 'template').map((k) => `"${k}:${vmName(c.course, k)}"`).join(' ');
  return `${head(c)}fail=0
for spec in ${vmTargets}; do
  key="\${spec%%:*}"; name="\${spec#*:}"
  id="$(vmid "$name")"
  if [ -z "$id" ]; then
    if taken "$name"; then echo "SKIPPED $name: it is not in $D, so it is not a lab VM"; fail=1; continue; fi
    if [ -d "$D/$name" ]; then rm -rf "$D/$name"; echo "$key ($name): removed its leftover folder"; else echo "$key ($name): not there, nothing to remove"; fi
    continue
  fi
  echo "Removing $key ($name) ..."
  vim-cmd vmsvc/power.off "$id" >/dev/null 2>&1 || true
  if vim-cmd vmsvc/destroy "$id" >/dev/null; then
    rm -rf "$D/$name"
    echo "  removed"
  else echo "  FAILED to remove $name"; fail=1; fi
done
${
  targets.includes('template')
    ? `if [ -f "$D/${BASE}" ]; then vmkfstools -U "$D/${BASE}" && echo "Removed the cloud image."; else echo "The cloud image is not there, nothing to remove."; fi
`
    : ''
}if [ "$fail" -eq 0 ]; then echo "Done."; fi
exit "$fail"
`;
}

const SH = { shell: 'sh -s' };

function hostHint(c, stderr, secrets, pub) {
  if (secrets?.password) return passwordHint(stderr, c.esxiHost);
  if (/Permission denied/i.test(stderr)) {
    return `\n${c.esxiHost} did not accept this PC's ssh key. Either enter the root password above, or add the contents of ${pub?.file ?? 'your public key file'} to /etc/ssh/keys-root/authorized_keys on the host.\n`;
  }
  if (/timed out|No route to host|Connection refused|Could not resolve/i.test(stderr)) {
    return `\nCould not reach ${c.esxiHost}. Check the address, and that SSH is started on the host (Host > Actions > Services > Enable Secure Shell).\n`;
  }
  return '';
}

/** Runs one script on the host, showing its output. */
async function onHost(ctx, script, timeoutMs) {
  const { c, out, signal, secrets, pub } = ctx;
  const res = await runSshScript(c.course.sshKeys, c.esxiHost, script, out.pipe, signal, timeoutMs, { ...SH, password: secrets?.password });
  if (!res.ok && res.exitCode === 255) {
    const hint = hostHint(c, res.stderr, secrets, pub);
    if (hint) out.err(hint);
  }
  return res;
}

export async function getState(course, c, signal, secrets) {
  const res = await runSshScript(course.sshKeys, c.esxiHost, stateScript(c), undefined, signal, 60_000, { ...SH, password: secrets?.password });
  if (!res.ok) {
    return {
      reachable: false,
      error: (res.stderr.trim() || `ssh exited with code ${res.exitCode}`) + hostHint(c, res.stderr, secrets, findPublicKey(course.sshKeys)),
    };
  }
  const state = parseState(res.stdout, c, jobState(jobKey(course, c.platform)));
  if (state.reachable && state.vms.cp1.status === 'running') Object.assign(state, await readNodes(course, c, signal));
  return state;
}

async function create(ctx) {
  const { c, out, signal, pub } = ctx;
  const made = await onHost(ctx, createScript(c, pub.key), 40 * 60_000);
  if (!made.ok) return out.done(false, made.exitCode);
  for (const key of VM_KEYS) {
    if (made.stdout.includes(`Creating ${key} (`)) await runLocal('ssh-keygen', ['-R', ipOf(c, key)], { signal });
  }
  return (await waitForSsh(c, out, signal)) ?? prepareNodes(c, out, signal);
}

const hostStep = (script, timeoutMs) => async (ctx, ...args) => {
  const res = await onHost(ctx, script(ctx.c, ...args), timeoutMs);
  return ctx.out.done(res.ok, res.exitCode);
};

export const driver = {
  meta,
  preflight: hostStep(preflightScript, 120_000),
  create,
  destroy: hostStep(destroyScript, 10 * 60_000),
  power: hostStep(powerScript, 10 * 60_000),
  snapshot: hostStep((c, op, name, opts) => snapshotScript(c, op, name, opts?.keep), 15 * 60_000),
};

export const runStep = (course, step, c, onChunk, signal, extras, secrets) =>
  runDriverStep(driver, course, step, c, onChunk, signal, extras, secrets);
