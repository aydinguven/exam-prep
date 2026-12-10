import { after, before, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createServer } from 'vite';
import {
  destroyScript,
  parseLabState,
  parseNodeState,
  powerScript,
  clusterWaitScript,
  REMOVE_PHRASE,
  snapshotOpScript,
  stateScript,
  validateStepExtras,
} from '../scripts/lab-ops.mjs';
import { validateProvisionConfig } from '../scripts/lab-provision.mjs';
import { assembleLab, loadLabCourses, renderCoreLab } from '../scripts/courses.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

// Every test runs once per course: the core must behave the same whatever the course is called.
for (const course of loadLabCourses()) {
const TASK = readdirSync(course.tasksDir).find((id) => !course.isExamTask(id));
const TAG = `${course.code}1`;
const OPT = `/opt/${course.cmd}`;

const { config } = validateProvisionConfig({
  proxmoxHost: 'root@192.168.1.10',
  storage: 'local-lvm',
  bridge: 'vmbr0',
  gateway: '192.168.1.1',
  dns: '192.168.1.1',
  prefix: '24',
  ipCp1: '192.168.1.201',
  ipW1: '192.168.1.202',
  ipW2: '192.168.1.203',
  idTemplate: '9000',
  idCp1: '201',
  idW1: '202',
  idW2: '203',
}, course);

const vmLine = (key, id, st, ip, lock = '-') =>
  `VM ${key} ${id} ${st} name=${key === 'template' ? course.templateName : key} lock=${lock} ipconfig=${ip ? `ip=${ip}/24,gw=192.168.1.1` : '-'} template=${key === 'template' ? 1 : 0}`;
const snaps = (key, ...names) =>
  `SNAPS ${key} ${JSON.stringify([...names.map((name, i) => ({ name, snaptime: 1000 + i })), { name: 'current' }])}`;

describe(`${course.id}: reading the lab state from the host`, () => {
  it('reports a complete lab with its snapshots', () => {
    const out = [
      'HOST pve1',
      vmLine('template', 9000, 'stopped', ''),
      vmLine('cp1', 201, 'running', '192.168.1.201'),
      snaps('cp1', 'fresh-vms', 'clean-cluster'),
      vmLine('w1', 202, 'running', '192.168.1.202'),
      snaps('w1', 'fresh-vms', 'clean-cluster'),
      vmLine('w2', 203, 'running', '192.168.1.203'),
      snaps('w2', 'fresh-vms'),
      'CREATE exit 0',
      'CONF 9000 201 202 203 192.168.1.201 192.168.1.202 192.168.1.203 3',
      'HOSTCONF local-lvm vmbr0 192.168.1.1 1.1.1.1 24',
    ].join('\n');
    const s = parseLabState(out, config);
    assert.equal(s.host, 'pve1');
    assert.equal(s.qm, true);
    assert.equal(s.create, 'ok');
    assert.equal(s.confMismatch, false);
    assert.deepEqual(s.hostConf, {
      idTemplate: '9000',
      idCp1: '201',
      idW1: '202',
      idW2: '203',
      ipCp1: '192.168.1.201',
      ipW1: '192.168.1.202',
      ipW2: '192.168.1.203',
      storage: 'local-lvm',
      bridge: 'vmbr0',
      gateway: '192.168.1.1',
      dns: '1.1.1.1',
      prefix: '24',
    });
    assert.equal(parseLabState('HOST pve1\nCREATE none', config).hostConf, null);
    assert.deepEqual(
      ['template', 'cp1', 'w1', 'w2'].map((k) => s.vms[k].status),
      ['present', 'running', 'running', 'running'],
    );
    assert.deepEqual(s.snapshots, [
      { name: 'fresh-vms', time: 1000, on: ['cp1', 'w1', 'w2'] },
      { name: 'clean-cluster', time: 1001, on: ['cp1', 'w1'] },
    ]);
  });

  it('tells a half-made VM from one that is still being created', () => {
    const lines = [
      'HOST pve1',
      'VM template 9000 missing',
      vmLine('cp1', 201, 'stopped', '', 'clone'),
      vmLine('w1', 202, 'stopped', ''),
      'VM w2 203 missing',
    ];
    const interrupted = parseLabState([...lines, 'CREATE interrupted'].join('\n'), config);
    assert.equal(interrupted.vms.cp1.status, 'incomplete');
    assert.equal(interrupted.vms.w1.status, 'incomplete');
    assert.equal(interrupted.vms.w2.status, 'missing');
    assert.equal(interrupted.create, 'interrupted');

    const live = parseLabState([...lines, 'CREATE running'].join('\n'), config);
    assert.equal(live.vms.cp1.status, 'creating');
    assert.equal(live.vms.w1.status, 'creating');
  });

  it('flags ids that belong to other VMs, other addresses and a different lab.conf', () => {
    const out = [
      'HOST pve1',
      'VM template 9000 stopped name=win11 lock=- ipconfig=- template=0',
      'VM cp1 201 running name=nextcloud lock=- ipconfig=ip=192.168.1.50/24 template=0',
      vmLine('w1', 202, 'running', '192.168.1.99'),
      vmLine('w2', 203, 'stopped', '192.168.1.203'),
      'SNAPS w2 []',
      'CREATE none',
      'CONF 9000 301 302 303 192.168.1.201 192.168.1.202 192.168.1.203 2',
    ].join('\n');
    const s = parseLabState(out, config);
    assert.equal(s.vms.template.status, 'foreign');
    assert.equal(s.vms.cp1.status, 'foreign');
    assert.equal(s.vms.w1.status, 'mismatch');
    assert.equal(s.vms.w2.status, 'stopped');
    assert.equal(s.confMismatch, true);

    // The same leftover lab.conf with no VM behind it must not block a fresh start.
    assert.equal(parseLabState(out.replace(/ 2$/, ' 0'), config).confMismatch, false);
    // A template VM that never became a template is not something to clone from.
    const half = parseLabState(`HOST pve1\nVM template 9000 stopped name=${course.templateName} lock=- ipconfig=- template=0\nCREATE interrupted`, config);
    assert.equal(half.vms.template.status, 'incomplete');
  });

  it('says unknown, never absent, when the output does not prove it', () => {
    const empty = parseLabState('', config);
    assert.equal(empty.qm, false);
    assert.equal(empty.create, 'unknown');
    assert.equal(empty.vms.cp1.status, 'unknown');

    const noList = parseLabState(
      ['HOST pve1', vmLine('cp1', 201, 'running', '192.168.1.201'), 'SNAPS cp1 unknown'].join('\n'),
      config,
    );
    assert.equal(noList.snapshots, null);
    const garbled = parseLabState(
      ['HOST pve1', vmLine('cp1', 201, 'running', '192.168.1.201'), 'SNAPS cp1 {not json'].join('\n'),
      config,
    );
    assert.equal(garbled.snapshots, null);

    assert.equal(parseLabState('HOST x\nNOQM', config).qm, false);
    assert.deepEqual(parseNodeState(''), { w1: null, w2: null, cliInstalled: null, cliHash: null });
    assert.deepEqual(parseNodeState('NODE cp1 ok\nNODE w1 ok\nNODE w2 fail\nCLI missing'), {
      w1: true,
      w2: false,
      cliInstalled: false,
      cliHash: null,
    });
    assert.equal(parseNodeState('CLI abc123def456').cliHash, 'abc123def456');
  });

  it('builds a state script that only reads', () => {
    const script = stateScript(config);
    assert.doesNotMatch(script, /qm (destroy|stop|start|set|clone|rollback|snapshot|delsnapshot|unlock)\b/);
    assert.doesNotMatch(script, /\brm\b|>(?!\/dev\/null|&1)/);
  });
});

describe(`${course.id}: extra arguments of destructive steps`, () => {
  it('requires the typed phrase and known targets to remove VMs', () => {
    const ok = { targets: ['cp1', 'w1'], confirm: REMOVE_PHRASE };
    assert.equal(validateStepExtras('destroy', ok), null);
    assert.ok(validateStepExtras('destroy', { ...ok, confirm: 'yes' }));
    assert.ok(validateStepExtras('destroy', { ...ok, confirm: undefined }));
    assert.ok(validateStepExtras('destroy', { ...ok, targets: [] }));
    assert.ok(validateStepExtras('destroy', { ...ok, targets: ['cp1', '100'] }));
    assert.ok(validateStepExtras('destroy', { ...ok, targets: ['cp1', 'cp1'] }));
    assert.ok(validateStepExtras('destroy', { ...ok, targets: 'cp1' }));
    assert.ok(validateStepExtras('destroy', undefined));
  });

  it('validates snapshot names and the restore confirmation', () => {
    assert.equal(validateStepExtras('snap-save', { name: 'clean-cluster' }), null);
    assert.equal(validateStepExtras('snap-delete', { name: 'a_1' }), null);
    assert.equal(validateStepExtras('snap-restore', { name: 'fresh-vms', confirm: 'fresh-vms' }), null);
    assert.ok(validateStepExtras('snap-restore', { name: 'fresh-vms' }));
    assert.ok(validateStepExtras('snap-restore', { name: 'fresh-vms', confirm: 'other' }));
    for (const name of ["x'; reboot; '", 'a b', '$(id)', '1abc', '', 'current', undefined, 'a'.repeat(41)]) {
      assert.ok(validateStepExtras('snap-save', { name }), `accepted ${name}`);
    }
    assert.equal(validateStepExtras('preflight', undefined), null);
  });
});

// The generated scripts run here against a fake `qm` that only records what it was asked to do.
const hasBash = spawnSync('bash', ['-c', 'command -v awk >/dev/null && echo ok'], { encoding: 'utf8' }).stdout?.trim() === 'ok';

function runWithFakeQm(script, { names = {}, snapshots = {}, states = {} }) {
  const cases = (map, fmt) =>
    Object.entries(map)
      .map(([id, v]) => `      ${id}) ${fmt(v, id)} ;;`)
      .join('\n');
  const stub = `
exec 3>&1
qm() {
  echo "CALL $*" >&3
  case "$1" in
    status) case "$2" in
${cases(names, (_, id) => `echo "status: ${states[id] ?? 'running'}"`)}
      *) return 2 ;;
    esac ;;
    config) case "$2" in
${cases(names, (n) => `echo "name: ${n}"`)}
      *) return 2 ;;
    esac ;;
    listsnapshot) case "$2" in
${cases(snapshots, (list) => `printf '%s\\n' ${list.map((n) => `'\`-> ${n} 2026-12-07 10:00:00 ${course.labTag}'`).join(' ')} ' \`-> current You are here!'`)}
      *) return 2 ;;
    esac ;;
  esac
  return 0
}
sleep() { :; }
`;
  const res = spawnSync('bash', ['-s'], { input: stub + script, encoding: 'utf8' });
  const calls = res.stdout.split('\n').filter((l) => l.startsWith('CALL ')).map((l) => l.slice(5));
  return { status: res.status, stdout: res.stdout, calls };
}

describe(`${course.id}: generated host scripts against a fake qm`, { skip: hasBash ? false : 'bash not available' }, () => {
  it('never destroys an id whose VM is not named like a lab VM', () => {
    const script = destroyScript(config, ['cp1', 'w1', 'w2', 'template']);
    const run = runWithFakeQm(script, { names: { 201: 'cp1', 202: 'nextcloud', 9000: 'win11' } });
    const destroyed = run.calls.filter((c) => /^(destroy|stop|unlock) /.test(c));
    assert.deepEqual(destroyed, ['unlock 201', 'stop 201', 'destroy 201 --purge 1']);
    assert.match(run.stdout, /SKIPPED VM 202: it is named 'nextcloud'/);
    assert.match(run.stdout, /SKIPPED VM 9000/);
    assert.match(run.stdout, /w2 \(VM 203\): not there/);
    assert.equal(run.status, 1);
  });

  it('removes only the chosen lab VMs and succeeds', () => {
    const run = runWithFakeQm(destroyScript(config, ['w1']), { names: { 201: 'cp1', 202: 'w1', 203: 'w2' } });
    assert.deepEqual(
      run.calls.filter((c) => c.startsWith('destroy ')),
      ['destroy 202 --purge 1'],
    );
    assert.equal(run.status, 0);
    assert.doesNotMatch(run.stdout + run.calls.join('\n'), /lab\.conf/);
  });

  it('restore changes nothing unless all three VMs have the snapshot', () => {
    const names = { 201: 'cp1', 202: 'w1', 203: 'w2' };
    const partial = runWithFakeQm(snapshotOpScript(config, 'restore', 'clean'), {
      names,
      snapshots: { 201: ['clean'], 202: ['clean'], 203: ['clean-cluster'] },
    });
    assert.equal(partial.status, 1);
    assert.deepEqual(partial.calls.filter((c) => !c.startsWith('listsnapshot ')), []);
    assert.match(partial.stdout, /VM 203 has no snapshot clean\. Nothing was changed\./);

    const full = runWithFakeQm(snapshotOpScript(config, 'restore', 'clean'), {
      names,
      snapshots: { 201: ['clean'], 202: ['fresh-vms', 'clean'], 203: ['clean'] },
    });
    assert.equal(full.status, 0);
    assert.deepEqual(
      full.calls.filter((c) => c.startsWith('rollback ')),
      ['rollback 201 clean', 'rollback 202 clean', 'rollback 203 clean'],
    );
  });

  it('save refuses an existing name before snapshotting anything, and delete only touches VMs that have it', () => {
    const names = { 201: 'cp1', 202: 'w1', 203: 'w2' };
    const clash = runWithFakeQm(snapshotOpScript(config, 'save', 'clean'), {
      names,
      snapshots: { 201: [], 202: [], 203: ['clean'] },
    });
    assert.equal(clash.status, 1);
    assert.deepEqual(clash.calls.filter((c) => c.startsWith('snapshot ')), []);

    const del = runWithFakeQm(snapshotOpScript(config, 'delete', 'clean'), {
      names,
      snapshots: { 201: ['clean'], 202: ['other'], 203: ['clean'] },
    });
    assert.equal(del.status, 0);
    assert.deepEqual(
      del.calls.filter((c) => c.startsWith('delsnapshot ')),
      ['delsnapshot 201 clean', 'delsnapshot 203 clean'],
    );
  });
});

describe(`${course.id}: starting and shutting down the lab`, { skip: hasBash ? false : 'bash not available' }, () => {
  const names = { 201: 'cp1', 202: 'w1', 203: 'w2' };
  const powerCalls = (run) => run.calls.filter((c) => /^(start|shutdown|stop) /.test(c));

  it('starts only the stopped lab VMs', () => {
    const run = runWithFakeQm(powerScript(config, 'on'), { names, states: { 201: 'stopped', 202: 'running', 203: 'stopped' } });
    assert.equal(run.status, 0);
    assert.deepEqual(powerCalls(run), ['start 201', 'start 203']);
    assert.match(run.stdout, /w1 \(VM 202\) is already running/);
  });

  it('shuts down cleanly, forcing only as a fallback, and skips VMs already off', () => {
    const run = runWithFakeQm(powerScript(config, 'off'), { names, states: { 201: 'running', 202: 'running', 203: 'stopped' } });
    assert.equal(run.status, 0);
    assert.deepEqual(powerCalls(run).sort(), [
      'shutdown 201 --timeout 120 --forceStop 1',
      'shutdown 202 --timeout 120 --forceStop 1',
    ]);
    assert.match(run.stdout, /w2 \(VM 203\) is already off/);
  });

  it('waits on cp1 until every node is Ready and reporting, and gives up with the node list', () => {
    const fakeKubectl = (answers, leaseTime) => `
CALLS="$(mktemp)"
ADMIN_CONF="$(mktemp)"
trap 'rm -f "$CALLS" "$ADMIN_CONF"' EXIT
WAIT_TRIES=5
kubectl() {
  case "$*" in
    *kube-node-lease*)
      renew="${leaseTime}"
      [ -n "$renew" ] || renew="$(date -u +%Y-%m-%dT%H:%M:%S.000000Z)"
      printf 'cp1 %s\nw1 %s\nw2 %s\n' "$renew" "$renew" "$renew" ;;
    *jsonpath*)
      # Called inside $(...), so the count lives in a file.
      n=$(($(cat "$CALLS" 2>/dev/null || echo 0) + 1))
      echo "$n" >"$CALLS"
      case $n in
${answers.map((a, i) => `        ${i + 1}) printf '%b' '${a}' ;;`).join('\n')}
        *) printf '%b' '${answers[answers.length - 1]}' ;;
      esac ;;
    *) echo "NODE LIST" ;;
  esac
}
sudo() { return 1; }
sleep() { :; }
`;
    const run = (answers, leaseTime = '') =>
      spawnSync('bash', ['-s'], { input: fakeKubectl(answers, leaseTime) + clusterWaitScript(course), encoding: 'utf8' });
    const up = run(['', 'cp1 False\nw1 False\nw2 Unknown\n', 'cp1 True\nw1 True\nw2 Unknown\n', 'cp1 True\nw1 True\nw2 True\n']);
    assert.equal(up.status, 0, up.stderr);
    assert.deepEqual(up.stdout.trim().split('\n'), [
      'Waiting for the Kubernetes API ...',
      'Nodes Ready: 0 of 3',
      'Nodes Ready: 2 of 3',
      'Nodes Ready: 3 of 3',
      'The cluster is ready. System Pods may need another minute to settle.',
    ]);

    const stuck = run(['cp1 True\nw1 False\n']);
    assert.equal(stuck.status, 1);
    assert.match(stuck.stdout, /Nodes Ready: 1 of 2\nNot every node was Ready after 5 minutes:\nNODE LIST/);

    // The Ready saved before a shutdown does not count until the kubelets renew their leases.
    const stale = run(['cp1 True\nw1 True\nw2 True\n'], '2026-01-01T00:00:00.000000Z');
    assert.equal(stale.status, 1);
    assert.match(stale.stdout, /^Nodes Ready: 0 of 3\n/);
  });

  it('ends the wait at once on a cp1 where Kubernetes is not built yet', { skip: course.userBuildsCluster ? false : 'the cluster is built for the user in this course' }, () => {
    const prelude = `ADMIN_CONF=/nonexistent/admin.conf
kubectl() { echo "kubectl must not run" >&2; return 1; }
sleep() { :; }
`;
    const res = spawnSync('bash', ['-s'], { input: prelude + clusterWaitScript(course), encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr);
    assert.match(res.stdout, /^cp1 is up. Kubernetes is not set up on it yet/);
    assert.equal(res.stderr, '');
  });

  it('never touches an id whose VM is not named like a lab VM', () => {
    for (const op of ['on', 'off']) {
      const st = op === 'on' ? 'stopped' : 'running';
      const run = runWithFakeQm(powerScript(config, op), {
        names: { 201: 'cp1', 202: 'nextcloud' },
        states: { 201: st, 202: st },
      });
      assert.equal(run.status, 1);
      assert.deepEqual(powerCalls(run).map((c) => c.split(' ')[1]), ['201']);
      assert.match(run.stdout, /SKIPPED VM 202: it is named 'nextcloud'/);
      assert.match(run.stdout, /w2 \(VM 203\): not there/);
    }
  });
});

describe(`${course.id}: create progress`, () => {
  let vite;
  let mod;
  const vms = [
    { key: 'cp1', id: '201', ip: '192.168.1.201' },
    { key: 'w1', id: '202', ip: '192.168.1.202' },
    { key: 'w2', id: '203', ip: '192.168.1.203' },
  ];
  const texts = (log) => Object.fromEntries(mod.parseCreateProgress(log, '9000', vms).items.map((i) => [i.key, `${i.phase}: ${i.text}`]));

  before(async () => {
    globalThis.__EXAM_PREP_COURSE__ = course.id;
    vite = await createServer({ root, logLevel: 'silent', server: { middlewareMode: true }, appType: 'custom' });
    mod = await vite.ssrLoadModule('/src/lib/createProgress.ts');
  });
  after(async () => {
    await vite?.close();
  });

  it('keys on phrases that create-lab.sh still prints', () => {
    const script = renderCoreLab(course).get('proxmox/create-lab.sh');
    for (const phrase of [
      'echo "Downloading Ubuntu 24.04 cloud image ..."',
      'echo "Creating template $ID_TEMPLATE ..."',
      'echo "Template $ID_TEMPLATE exists, reusing it."',
      'echo "VM $id ($name) exists, leaving it alone."',
      'echo "Creating $name ($id) at $ip ..."',
      'echo -n "Waiting for $ip "',
      'echo " up"',
      'echo "Setting up names and keys on $ip ..."',
      'Lab VMs are ready',
      'die() { echo "ERROR: $*"',
    ]) {
      assert.ok(script.includes(phrase), `create-lab.sh no longer prints: ${phrase}`);
    }
  });

  it('follows a run from download to ready', () => {
    let log = '';
    assert.deepEqual(texts(log), {
      image: 'pending: waiting',
      cp1: 'pending: waiting',
      w1: 'pending: waiting',
      w2: 'pending: waiting',
    });
    log += 'Downloading Ubuntu 24.04 cloud image ...\n     0K ........ ........  5% 10.2M 55s\n 32768K ........ ........ 42% 11.0M 30s\n';
    assert.equal(texts(log).image, 'working: downloading, 42%');
    log += 'Creating template 9000 ...\n';
    assert.equal(texts(log).image, 'working: building the template');
    log += 'Creating cp1 (201) at 192.168.1.201 ...\n';
    assert.equal(texts(log).image, 'done: template built');
    assert.equal(texts(log).cp1, 'working: cloning the disk');
    log += 'Creating w1 (202) at 192.168.1.202 ...\n';
    assert.equal(texts(log).cp1, 'working: cloned and started');
    assert.equal(texts(log).w2, 'pending: waiting');
    log += 'Creating w2 (203) at 192.168.1.203 ...\nWaiting for 192.168.1.201 ...';
    assert.equal(texts(log).cp1, 'working: booting, waiting for ssh');
    assert.equal(texts(log).w2, 'working: cloned and started');
    log += '.. up\nWaiting for 192.168.1.202 ';
    assert.equal(texts(log).cp1, 'working: answers on ssh');
    log += ' up\nWaiting for 192.168.1.203  up\nSetting up names and keys on 192.168.1.201 ...\n';
    assert.equal(texts(log).cp1, 'working: setting up names and ssh keys');
    log += 'Setting up names and keys on 192.168.1.202 ...\n';
    assert.equal(texts(log).cp1, 'done: ready');
    log += 'Setting up names and keys on 192.168.1.203 ...\n\nLab VMs are ready:\n';
    const end = mod.parseCreateProgress(log, '9000', vms);
    assert.equal(end.finished, true);
    assert.ok(end.items.every((i) => i.phase === 'done'));
  });

  it('shows kept VMs and blames the part in flight on an error', () => {
    const log =
      'Template 9000 exists, reusing it.\nVM 201 (cp1) exists, leaving it alone.\nCreating w1 (202) at 192.168.1.202 ...\n' +
      'VM 203 (w2) exists, leaving it alone.\nWaiting for 192.168.1.201  up\nWaiting for 192.168.1.202 ......ERROR: 192.168.1.202 did not come up. Check the VM console.\n';
    const res = mod.parseCreateProgress(log, '9000', vms);
    assert.equal(res.error, '192.168.1.202 did not come up. Check the VM console.');
    const t = texts(log);
    assert.equal(t.image, 'done: template already there, reused');
    assert.equal(t.cp1, 'working: already existed; answers on ssh');
    assert.equal(t.w1, 'error: booting, waiting for ssh');
    assert.equal(t.w2, 'working: already existed, kept');

    const early = mod.parseCreateProgress('ERROR: qm not found. Run this on the Proxmox host as root.\n', '9000', vms);
    assert.equal(early.error, 'qm not found. Run this on the Proxmox host as root.');
    assert.equal(early.items[0].phase, 'error');
  });
});

describe(`${course.id}: in-app terminal helpers`, () => {
  it('holds output back until the terminal-device line is complete, then removes only that line', async () => {
    const { createMarkerFilter, clampSize, remoteCommand } = await import('../scripts/lab-terminal.mjs');
    let tty = null;
    const f = createMarkerFilter((t) => (tty = t));
    assert.equal(f.push(Buffer.from('Warning: something\r\n__LAB_T')).length, 0);
    assert.equal(f.push(Buffer.from('TY__/dev/pt')).length, 0);
    const out = f.push(Buffer.from('s/7\r\nubuntu@cp1:~$ '));
    assert.equal(tty, '/dev/pts/7');
    assert.equal(out.toString(), 'Warning: something\r\nubuntu@cp1:~$ ');
    assert.equal(f.push(Buffer.from('ls\r\n')).toString(), 'ls\r\n');

    // A device name that is not a pts path is never passed on to stty.
    let bad = null;
    const g = createMarkerFilter((t) => (bad = t));
    g.push(Buffer.from('__LAB_TTY__/dev/pts/1; reboot\r\n'));
    assert.equal(bad, null);

    // If the line never comes, nothing is lost.
    const h = createMarkerFilter(() => {});
    h.push(Buffer.from('motd without marker'));
    assert.equal(h.flush().toString(), 'motd without marker');

    assert.deepEqual(clampSize(120, 40), { cols: 120, rows: 40 });
    assert.deepEqual(clampSize('120; reboot', -5), { cols: 100, rows: 5 });
    assert.deepEqual(clampSize(99999, 1.5), { cols: 400, rows: 30 });
    assert.match(remoteCommand('x', 'y'), /stty rows 30 cols 100 /);
  });

  it('refuses hosts that are not plain ssh targets', async () => {
    const { openTerminal } = await import('../scripts/lab-terminal.mjs');
    assert.throws(() => openTerminal({ host: '-oProxyCommand=calc', cols: 80, rows: 24 }, () => {}, () => {}));
    assert.throws(() => openTerminal({ host: 'cp1; reboot', cols: 80, rows: 24 }, () => {}, () => {}));
    assert.throws(() => openTerminal({ host: undefined }, () => {}, () => {}));
  });
});

describe(`${course.id}: terminal window layout`, () => {
  let vite;
  let mod;
  before(async () => {
    globalThis.__EXAM_PREP_COURSE__ = course.id;
    vite = await createServer({ root, logLevel: 'silent', server: { middlewareMode: true }, appType: 'custom' });
    mod = await vite.ssrLoadModule('/src/lib/terminalStore.ts');
  });
  after(async () => {
    await vite?.close();
  });

  it('docks on the right by default and ignores a malformed saved layout', () => {
    assert.equal(mod.DEFAULT_LAYOUT.position, 'right');
    for (const raw of [null, '', 'not json', '42', '{"position":"top","width":"wide","float":7}']) {
      assert.deepEqual(mod.parseLayout(raw), mod.DEFAULT_LAYOUT);
    }
    const saved = mod.parseLayout('{"position":"float","width":500,"float":{"x":10,"y":20}}');
    assert.equal(saved.position, 'float');
    assert.equal(saved.width, 500);
    assert.deepEqual(saved.float, { ...mod.DEFAULT_LAYOUT.float, x: 10, y: 20 });
  });

  it('keeps the page readable beside a right dock', () => {
    const l = mod.clampLayout({ ...mod.DEFAULT_LAYOUT, width: 5000 }, 1280, 800);
    assert.equal(l.width, 1280 - 220 - 420);
    assert.equal(mod.clampLayout({ ...mod.DEFAULT_LAYOUT, width: 10 }, 1280, 800).width, 320);
  });

  it('never lets a floating window leave the screen', () => {
    for (const [x, y] of [[9000, 9000], [-9000, -9000]]) {
      const { float: f } = mod.clampLayout({ ...mod.DEFAULT_LAYOUT, float: { x, y, w: 760, h: 440 } }, 1000, 700);
      assert.ok(f.y >= 0 && f.y <= 700 - 40, `bar on screen vertically: ${f.y}`);
      assert.ok(f.x + f.w >= 80 && f.x <= 1000 - 80, `bar reachable horizontally: ${f.x}`);
    }
    const { float: big } = mod.clampLayout({ ...mod.DEFAULT_LAYOUT, float: { x: 0, y: 0, w: 9000, h: 9000 } }, 1000, 700);
    assert.deepEqual([big.w, big.h], [1000, 700]);
  });
});

describe(`${course.id}: what a failed check found`, () => {
  let vite;
  let mod;
  const bash = spawnSync('bash', ['-c', 'echo ok'], { encoding: 'utf8' }).stdout?.trim() === 'ok';
  const b64 = (s) => (s ? Buffer.from(s, 'utf8').toString('base64') : '-');
  const detail = (over) => ({ exitCode: 1, late: false, cmd: 'bash -c ...', output: '', trace: '', ...over });

  before(async () => {
    globalThis.__EXAM_PREP_COURSE__ = course.id;
    vite = await createServer({ root, logLevel: 'silent', server: { middlewareMode: true }, appType: 'custom' });
    mod = await vite.ssrLoadModule('/src/lib/checkDetails.ts');
  });
  after(async () => {
    await vite?.close();
  });

  it('reads detail lines and leaves the result line alone', () => {
    const text = [
      '  FAIL  Node w2 is Ready',
      `${TAG}D ${TASK} 0 1 0 ${b64('bash -c x')} ${b64('çıktı\n')} ${b64("+ '[' False = True ']'\n")}`,
      `${TAG}D ${TASK} 2 3 1 ${b64('wait_for 30 probe')} - -`,
      'Paste this line into the app:',
      `${TAG} ${TASK} 010`,
    ].join('\r\n');
    const d = mod.parseCheckDetails(text)[TASK];
    assert.deepEqual(Object.keys(d), ['0', '2']);
    assert.equal(d[0].output, 'çıktı');
    assert.equal(d[2].late, true);
    assert.equal(d[2].exitCode, 3);
    const shown = mod.stripDetailLines(text);
    assert.ok(!shown.includes(`${TAG}D`));
    assert.ok(shown.includes(`${TAG} ${TASK} 010`) && shown.includes('FAIL  Node w2'));
  });

  it('gives found and expected only for a comparison that really failed', () => {
    const ex = (trace, cmd = 'bash -c ...') => mod.explainCheck(detail({ trace, cmd }));
    assert.deepEqual(
      (({ found, expected }) => ({ found, expected }))(ex("++ kubectl get node w2\n+ '[' False = True ']'\n")),
      { found: 'False', expected: 'True' },
    );
    assert.equal(ex("+ '[' '' = 10.96.0.10 ']'\n").found, '');
    assert.equal(ex("+ '[' 2 -ge 3 ']'\n").expected, 'at least 3');
    assert.equal(ex("+ [[ abc == \\a\\b\\d ]]\n").expected, 'abd');
    assert.equal(ex(`+ '[' -f ${OPT}/out.txt ']'\n`).expected, `the file ${OPT}/out.txt to exist`);
    // "|| exit 1" after the comparison still points at the comparison.
    assert.equal(ex("+ '[' a = b ']'\n+ exit 1\n").found, 'a');

    // A "must not" check fails when its comparison holds: no found/expected to give.
    const held = ex("+ '[' yes = yes ']'\n", "bash -c '! [ \"$(x)\" = yes ]'");
    assert.equal(held.found, undefined);
    assert.equal(held.lastStep, '[ yes = yes ]');
    assert.equal(ex("+ '[' -f /x ']'\n", "bash -c '! [ -f /x ]'").found, undefined);
    // The last step was not a comparison (an earlier one passed): show the step, claim nothing.
    const grep = ex("+ '[' -n 10.0.0.1 ']'\n+ grep -qF -- backend /opt/out\n");
    assert.equal(grep.found, undefined);
    assert.equal(grep.lastStep, 'grep -qF -- backend /opt/out');
    // No trace at all (a plain kubectl command): just its output.
    const plain = mod.explainCheck(detail({ cmd: 'kubectl -n x get sa deployer', output: 'Error from server (NotFound)' }));
    assert.deepEqual([plain.found, plain.lastStep, plain.output], [undefined, undefined, 'Error from server (NotFound)']);
    assert.equal(mod.explainCheck(detail({ cmd: `test -s ${OPT}/a.txt` })).expected, `${OPT}/a.txt to have content`);
    assert.match(mod.explainCheck(detail({ late: true, trace: "+ '[' a = b ']'\n" })).note, /run the check again/);
  });

  it('undoes the quoting of a real bash trace', { skip: !bash }, () => {
    const script = `v="$(printf 'a b\\nc')"; e=""; q="it's"; [ "$v" = "$e" ] || [ "$q" = "x y" ]`;
    const res = spawnSync('bash', ['-c', `PS4='+ ' BASH_XTRACEFD=7 bash -x -c "$1" 7>&1 >/dev/null 2>&1`, '_', script], { encoding: 'utf8' });
    const first = mod.explainCheck(detail({ trace: res.stdout.slice(0, res.stdout.lastIndexOf("+ '['")) }));
    assert.deepEqual([first.found, first.expected], ['a b\nc', '']);
    const last = mod.explainCheck(detail({ trace: res.stdout }));
    assert.deepEqual([last.found, last.expected], ["it's", 'x y']);
  });

  it('lib.sh reports the same results with details on, and one record per failed check', { skip: !bash }, () => {
    const script = `
      set -u
      export LAB_DIR="$1"; source "$LAB_DIR/lib.sh"
      sleep() { :; }; export -f sleep
      slow() { [ -f "$T/ready" ] || { touch "$T/ready"; return 1; }; }
      T="$(mktemp -d)"; export T
      run() {
        check "passes" true
        check "compares" bash -c '[ "$(echo False)" = "True" ]'
        check "reads its own stderr" bash -c 'f() { echo quiet >&2; }; [ "$(f 2>&1)" = quiet ]'
        check "plain command" ls /definitely/not/here
        check "local function" slow
        check "waits" wait_for 2 bash -c 'echo still starting; false'
      }
      rm -f "$T/ready"; TRAINER_BITS_FILE="$T/b1" run >/dev/null
      rm -f "$T/ready"; TRAINER_BITS_FILE="$T/b2" TRAINER_DETAILS_FILE="$T/d" run >/dev/null
      echo "$(cat "$T/b1") $(cat "$T/b2")"; sed 's/^/${TAG}D t /' "$T/d"; rm -rf "$T"
    `;
    // The assembled lab folder is what runs on cp1; a private copy keeps test files from racing.
    const lab = assembleLab(course, mkdtempSync(join(tmpdir(), `lab-${course.id}-`)));
    const res = spawnSync('bash', ['-c', script, '_', lab.replace(/\\/g, '/')], { encoding: 'utf8' });
    rmSync(lab, { recursive: true, force: true });
    const [first, ...rest] = res.stdout.trim().split('\n');
    assert.equal(first, '101000 101000', res.stderr);
    const d = mod.parseCheckDetails(rest.join('\n')).t;
    assert.deepEqual(Object.keys(d), ['1', '3', '4', '5']);
    assert.deepEqual([mod.explainCheck(d[1]).found, mod.explainCheck(d[1]).expected], ['False', 'True']);
    assert.match(d[3].output, /No such file/);
    assert.equal(d[5].output, 'still starting');
    assert.equal(d[5].late, false);
  });
});
}
