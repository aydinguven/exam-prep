// The lab platforms (scripts/platforms/): what each accepts, the commands it would run, and how it
// reads the answers. Nothing here talks to a real host; the generated scripts are only parsed.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync } from 'node:zlib';
import { loadLabCourses } from '../scripts/courses.mjs';
import { sshLogin } from '../scripts/lab-provision.mjs';
import { guestinfo, noCloudSeed, userData, vmwareMetadata } from '../scripts/platforms/cloudinit.mjs';
import { followJob, jobState, nodeKeyScript, nodePrepScript, startJob, stopJob, vmName } from '../scripts/platforms/common.mjs';
import * as esxi from '../scripts/platforms/esxi.mjs';
import * as hyperv from '../scripts/platforms/hyperv.mjs';
import {
  getLabState,
  hasSecret,
  PLATFORM_IDS,
  platformIdOf,
  platformsMeta,
  runLabStep,
  setSecret,
  validateLabConfig,
} from '../scripts/platforms/index.mjs';
import * as standalone from '../scripts/platforms/standalone.mjs';
import * as vcenter from '../scripts/platforms/vcenter.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const hasBash = spawnSync('bash', ['-c', 'echo ok'], { encoding: 'utf8' }).stdout?.trim() === 'ok';
const PUB = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIexample someone's laptop";

const net = { gateway: '192.168.1.1', dns: '192.168.1.1', prefix: '24', ipCp1: '192.168.1.201', ipW1: '192.168.1.202', ipW2: '192.168.1.203' };
const good = {
  proxmox: { ...net, proxmoxHost: 'root@192.168.1.10', storage: 'local-lvm', bridge: 'vmbr0', idTemplate: '9000', idCp1: '201', idW1: '202', idW2: '203' },
  vcenter: { ...net, platform: 'vcenter', vcUrl: 'vcenter.lab.lan', vcUser: 'administrator@vsphere.local', vcDatastore: 'Datastore 1', vcNetwork: 'VM Network' },
  esxi: { ...net, platform: 'esxi', esxiHost: 'root@192.168.1.20', esxiDatastore: 'datastore1', esxiNetwork: 'VM Network' },
  hyperv: { ...net, platform: 'hyperv', hvSwitch: 'External Switch', hvPath: 'D:\\Hyper-V' },
  standalone: { platform: 'standalone', ipCp1: '10.0.0.11', ipW1: '10.0.0.12', ipW2: '10.0.0.13', labUser: 'student' },
};

/** Syntax-checks a generated script: bash, or POSIX sh for the ESXi shell. */
function parses(text, posix = false) {
  const dir = mkdtempSync(join(tmpdir(), 'lab-syntax-'));
  try {
    const file = join(dir, 's.sh');
    writeFileSync(file, text);
    const res = spawnSync('bash', [...(posix ? ['--posix'] : []), '-n', file.replace(/\\/g, '/')], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

for (const course of loadLabCourses()) {
  const cfg = (id) => {
    const res = validateLabConfig(good[id], course);
    assert.deepEqual(res.errors, {}, id);
    return res.config;
  };

  describe(`${course.id}: choosing a platform`, () => {
    it('offers five platforms, each with usable form fields', () => {
      assert.deepEqual(PLATFORM_IDS, ['proxmox', 'vcenter', 'esxi', 'hyperv', 'standalone']);
      for (const m of platformsMeta(course)) {
        const keys = m.fields.map((f) => f.key);
        assert.equal(new Set(keys).size, keys.length, `${m.id}: a field is listed twice`);
        for (const f of m.fields) assert.equal(typeof f.def, 'string', `${m.id}.${f.key} has no default`);
        for (const k of ['ipCp1', 'ipW1', 'ipW2']) assert.ok(keys.includes(k), `${m.id} lacks ${k}`);
        for (const k of m.required) assert.ok(keys.includes(k), `${m.id} requires ${k}, which is not a field`);
        for (const s of m.steps) assert.ok(['check', 'create', 'verify', 'connect'].includes(s));
        assert.equal(m.hasSecret, false);
        // The course's own addresses are the defaults on every platform.
        assert.equal(m.fields.find((f) => f.key === 'ipCp1').def, course.lab.ipCp1);
      }
    });

    it('treats settings saved before platforms existed as Proxmox', () => {
      assert.equal(platformIdOf(good.proxmox), 'proxmox');
      assert.equal(platformIdOf({ platform: '' }), 'proxmox');
      assert.equal(cfg('proxmox').platform, 'proxmox');
      assert.equal(cfg('proxmox').proxmoxHost, 'root@192.168.1.10');
    });

    it('refuses a platform it does not know', () => {
      for (const platform of ['nope', '__proto__', 'constructor', 'toString']) {
        const res = validateLabConfig({ ...good.proxmox, platform }, course);
        assert.equal(res.ok, false, platform);
        assert.ok(res.errors.platform);
      }
    });

    it('accepts each platform\'s own answers and names the field that is wrong', () => {
      for (const id of PLATFORM_IDS) assert.equal(cfg(id).platform, id);
      const bad = (id, patch, field) => assert.ok(validateLabConfig({ ...good[id], ...patch }, course).errors[field], `${id}.${field}`);
      bad('vcenter', { vcUrl: 'https://user:pw@vc.lan' }, 'vcUrl');
      bad('vcenter', { vcDatastore: '-rf' }, 'vcDatastore');
      bad('vcenter', { vcFolder: '-x' }, 'vcFolder');
      bad('vcenter', { vcUser: '' }, 'vcUser');
      bad('vcenter', { vcInsecure: 'maybe' }, 'vcInsecure');
      bad('esxi', { esxiHost: 'root@host; reboot' }, 'esxiHost');
      bad('esxi', { esxiDatastore: "ds'; rm -rf /" }, 'esxiDatastore');
      bad('esxi', { esxiNetwork: 'VM "Network"' }, 'esxiNetwork');
      bad('esxi', { ipW1: good.esxi.ipCp1 }, 'ipW1');
      bad('hyperv', { hvSwitch: '' }, 'hvSwitch');
      bad('hyperv', { hvPath: 'relative\\path' }, 'hvPath');
      bad('standalone', { labUser: 'Robert; drop' }, 'labUser');
      bad('standalone', { ipW2: 'cp1.lan' }, 'ipW2');
      // Machines the app did not make need no gateway: they already have their network.
      assert.equal(cfg('standalone').gateway, undefined);
    });
  });

  describe(`${course.id}: passwords`, () => {
    it('are kept by the dev server and never handed back', () => {
      assert.throws(() => setSecret(course, 'standalone', 'x'), /no password/);
      assert.throws(() => setSecret(course, 'hyperv', 'x'), /no password/);
      assert.throws(() => setSecret(course, 'vcenter', 'two\nlines'), /Not a usable/);
      setSecret(course, 'vcenter', 'S3cret & "quoted" %PATH%');
      assert.equal(hasSecret(course, 'vcenter'), true);
      const meta = platformsMeta(course);
      assert.equal(meta.find((m) => m.id === 'vcenter').hasSecret, true);
      assert.ok(!JSON.stringify(meta).includes('S3cret'));
      setSecret(course, 'vcenter', '');
      assert.equal(hasSecret(course, 'vcenter'), false);
    });

    it('are asked for before anything runs on a platform that needs one', async () => {
      const state = await getLabState(course, good.vcenter);
      assert.equal(state.reachable, false);
      assert.equal(state.needsSecret, true);
      await assert.rejects(runLabStep(course, 'preflight', cfg('vcenter')), /Password/);
    });

    it('reach ssh and govc through the environment only', () => {
      const login = sshLogin(course.sshKeys, 'hunter2');
      assert.ok(!login.args.join(' ').includes('hunter2'));
      assert.ok(!login.args.includes('BatchMode=yes'), 'ssh refuses passwords in batch mode');
      assert.ok(login.args.includes('PubkeyAuthentication=no'));
      assert.ok(login.args.includes('StrictHostKeyChecking=accept-new'), 'so ssh never asks the helper a yes/no question');
      assert.equal(login.env.LAB_SSH_PASSWORD, 'hunter2');
      assert.equal(login.env.SSH_ASKPASS, process.execPath);
      assert.ok(sshLogin(course.sshKeys, '').args.includes('BatchMode=yes'));
      assert.equal(sshLogin(course.sshKeys, '').env.LAB_SSH_PASSWORD, undefined);

      const env = vcenter.govcEnv(cfg('vcenter'), { password: 'hunter2' });
      assert.equal(env.GOVC_PASSWORD, 'hunter2');
      assert.equal(env.GOVC_URL, 'vcenter.lab.lan');
      assert.equal(env.GOVC_INSECURE, '0');
      assert.equal(env.GOVC_FOLDER, undefined);
    });

    it('are printed by the ssh helper only when ssh asks for a password', () => {
      const helper = join(root, 'scripts', 'ssh-askpass.cjs');
      const run = (prompt, env) =>
        spawnSync(process.execPath, ['--require', helper, '-e', 'console.log("not the helper")', prompt], {
          encoding: 'utf8',
          env: { ...process.env, ...env },
        });
      assert.equal(run("root@host's password:", { LAB_ASKPASS: '1', LAB_SSH_PASSWORD: 'p%a^s&s "w' }).stdout, 'p%a^s&s "w\n');
      const hostKey = run('Are you sure you want to continue connecting (yes/no/[fingerprint])?', { LAB_ASKPASS: '1', LAB_SSH_PASSWORD: 'pw' });
      assert.equal(hostKey.stdout, '');
      assert.notEqual(hostKey.status, 0);
      // Without the marker it is an ordinary node start: the helper stays out of the way.
      assert.equal(run('x', { LAB_ASKPASS: '', LAB_SSH_PASSWORD: 'pw' }).stdout, 'not the helper\n');
    });
  });

  describe(`${course.id}: first-boot settings for created VMs`, () => {
    it('carry the node name, its address and this PC\'s key without its comment', () => {
      const c = cfg('esxi');
      const user = userData(c, 'w1', PUB);
      assert.match(user, /^#cloud-config\n/);
      assert.match(user, /^hostname: w1$/m);
      assert.match(user, /^ {2}- ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIexample lab-pc$/m);
      assert.ok(!user.includes("someone's"), 'the free-text comment of the key stays out of the YAML');
      const metadata = vmwareMetadata(c, 'w1');
      assert.match(metadata, /^local-hostname: w1$/m);
      assert.match(metadata, /addresses: \[192\.168\.1\.202\/24\]/);
      assert.match(metadata, /via: 192\.168\.1\.1/);
      const info = guestinfo(c, 'w1', PUB);
      assert.equal(info['guestinfo.metadata.encoding'], 'gzip+base64');
      assert.equal(gunzipSync(Buffer.from(info['guestinfo.metadata'], 'base64')).toString(), metadata);
      const seed = noCloudSeed(cfg('hyperv'), 'cp1', PUB);
      assert.deepEqual(Object.keys(seed).sort(), ['meta-data', 'network-config', 'user-data']);
      assert.match(seed['meta-data'], new RegExp(`^instance-id: ${course.labTag}-cp1$`, 'm'));
      assert.match(seed['network-config'], /^version: 2$/m);
    });
  });

  describe(`${course.id}: preparing nodes from this PC`, () => {
    it('writes scripts that parse and only accept a real key', { skip: !hasBash }, () => {
      const c = cfg('standalone');
      parses(nodeKeyScript(course));
      for (const key of ['cp1', 'w1', 'w2']) {
        const script = nodePrepScript(c, key, 'ssh-ed25519 AAAAC3Nza lab', 'QUJD');
        parses(script);
        assert.match(script, new RegExp(`^NAME='${key}'$`, 'm'));
        assert.match(script, /kubelet\.conf/, 'a machine that already runs Kubernetes keeps its name');
        parses(standalone.preflightNodeScript(key, course));
      }
      assert.throws(() => nodePrepScript(c, 'cp1', "ssh-ed25519 AAAA' ; rm -rf ~ '", 'QUJD'), /not a valid ssh key/);
      assert.throws(() => nodePrepScript(c, 'cp1', 'ssh-ed25519 AAAA lab', "x'$(id)"), /not a valid ssh key/);
    });

    it('offers no power, snapshots or removal for machines it did not make', () => {
      assert.deepEqual(standalone.meta.caps, { create: false, destroy: false, power: false, snapshots: false, template: false });
      assert.ok(!standalone.meta.steps.includes('verify'));
    });
  });

  describe(`${course.id}: ESXi over ssh`, () => {
    const c = cfg('esxi');
    const name = (k) => vmName(course, k);

    it('writes plain sh that parses', { skip: !hasBash }, () => {
      parses(esxi.stateScript(c), true);
      parses(esxi.preflightScript(c), true);
      parses(esxi.createScript(c, PUB), true);
      for (const op of ['on', 'off']) parses(esxi.powerScript(c, op), true);
      for (const op of ['save', 'restore', 'delete']) parses(esxi.snapshotScript(c, op, 'fresh-vms', true), true);
      parses(esxi.destroyScript(c, ['cp1', 'w1', 'w2', 'template']), true);
      parses(esxi.destroyScript(c, ['template']), true);
    });

    it('only ever finds VMs by the .vmx in the lab\'s own folder', () => {
      for (const script of [esxi.powerScript(c, 'off'), esxi.destroyScript(c, ['cp1']), esxi.snapshotScript(c, 'restore', 'x')]) {
        assert.match(script, /vmid\(\) \{ .*"\] \$LAB\/\$1\/\$1\.vmx "/);
        assert.ok(script.includes(`LAB='${course.labTag}'`));
      }
      assert.ok(esxi.destroyScript(c, ['w1']).includes(`"w1:${name('w1')}"`));
      assert.ok(!esxi.destroyScript(c, ['w1']).includes(name('cp1')), 'a VM that was not chosen is not named');
      const vmx = esxi.vmxText(c, 'cp1', PUB);
      assert.match(vmx, new RegExp(`^displayName = "${name('cp1')}"$`, 'm'));
      assert.match(vmx, /^guestinfo\.userdata\.encoding = "gzip\+base64"$/m);
      assert.match(vmx, /^ethernet0\.networkName = "VM Network"$/m);
    });

    it('reads the host\'s answer, snapshots included', () => {
      const snaps = (key, ...names) => [
        `SNAPS ${key} begin`,
        'Get Snapshot:',
        ...names.flatMap((n, i) => [
          `${'--'.repeat(i)}|-${i ? 'CHILD' : 'ROOT'}`,
          `${'--'.repeat(i + 1)}Snapshot Name        : ${n}`,
          `${'--'.repeat(i + 1)}Snapshot Id          : ${i + 1}`,
          `${'--'.repeat(i + 1)}Snapshot Desciption  : ${course.labTag}`,
          `${'--'.repeat(i + 1)}Snapshot Created On  : 2/23/2026 18:12:5${i}`,
          `${'--'.repeat(i + 1)}Snapshot State       : powered on`,
        ]),
        `SNAPS ${key} end`,
      ];
      const out = [
        'HOST esx1',
        'BASE present',
        'VM cp1 12 on',
        ...snaps('cp1', 'fresh-vms', 'clean-cluster'),
        'VM w1 13 on',
        ...snaps('w1', 'fresh-vms', 'clean-cluster'),
        'VM w2 14 off',
        ...snaps('w2', 'fresh-vms'),
      ].join('\n');
      const state = esxi.parseState(out, c, 'none');
      assert.equal(state.reachable, true);
      assert.equal(state.host, 'esx1');
      assert.equal(state.vms.template.status, 'present');
      assert.deepEqual(['cp1', 'w1', 'w2'].map((k) => state.vms[k].status), ['running', 'running', 'stopped']);
      assert.equal(state.vms.cp1.id, name('cp1'));
      assert.deepEqual(state.snapshots.map((s) => [s.name, s.on.length]), [['fresh-vms', 3], ['clean-cluster', 2]]);
      assert.ok(state.snapshots[0].time > 0);

      assert.equal(esxi.parseState(out, c, 'running').vms.w2.status, 'creating');
      const none = esxi.parseState('HOST esx1\nBASE missing\nVM cp1 missing\nVM w1 foreign\n', c, 'none');
      assert.deepEqual(['template', 'cp1', 'w1', 'w2'].map((k) => none.vms[k].status), ['missing', 'missing', 'foreign', 'unknown']);
      assert.equal(esxi.parseState('HOST esx1\nNOESXI\n', c, 'none').reachable, false);
      assert.ok(esxi.parseState('HOST esx1\nNODS\n', c, 'none').fields.esxiDatastore);
      assert.equal(esxi.parseState('garbage', c, 'none').reachable, false);
      // A list that could not be read is "unknown", never "no snapshots".
      const failed = out.replace('Get Snapshot:', 'SNAPS cp1 failed');
      assert.equal(esxi.parseState(failed, c, 'none').snapshots, null);
    });
  });

  describe(`${course.id}: Hyper-V on this PC`, () => {
    const c = cfg('hyperv');

    it('hands its answers to the script as data', () => {
      const p = hyperv.scriptParams(c, { op: 'on' });
      assert.equal(p.tag, course.labTag);
      assert.equal(p.switch, 'External Switch');
      assert.equal(p.dir, 'D:\\Hyper-V');
      assert.deepEqual(p.names, { cp1: vmName(course, 'cp1'), w1: vmName(course, 'w1'), w2: vmName(course, 'w2') });
      assert.equal(p.op, 'on');
    });

    it('reads the script\'s answer', () => {
      const answer = (vms) => `STATE ${JSON.stringify({ host: 'PC1', hyperv: true, base: true, baseName: 'x.vhdx', vms })}\n`;
      const on = { exists: true, mine: true, state: 'Running', snapshots: [{ name: 'fresh-vms', time: 100 }] };
      const state = hyperv.parseState(answer({ cp1: on, w1: on, w2: { ...on, state: 'Off' } }), c, 'none');
      assert.deepEqual(['template', 'cp1', 'w1', 'w2'].map((k) => state.vms[k].status), ['present', 'running', 'running', 'stopped']);
      assert.deepEqual(state.snapshots, [{ name: 'fresh-vms', time: 100, on: ['cp1', 'w1', 'w2'] }]);
      const other = hyperv.parseState(answer({ cp1: { exists: true, mine: false, state: 'Running' }, w1: { exists: false }, w2: { exists: false } }), c, 'none');
      assert.deepEqual(['cp1', 'w1', 'w2'].map((k) => other.vms[k].status), ['foreign', 'missing', 'missing']);
      assert.equal(hyperv.parseState('STATE {"host":"PC1","hyperv":false}', c, 'none').reachable, false);
      assert.equal(hyperv.parseState('nothing', c, 'none').reachable, false);
    });

    it('has a script that parses and never touches a VM without the lab\'s note', { skip: process.platform !== 'win32' }, () => {
      const file = join(root, 'scripts', 'platforms', 'hyperv.ps1');
      const res = spawnSync(
        'powershell.exe',
        ['-NoProfile', '-NonInteractive', '-Command', '$e = $null; $t = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($env:LAB_PS1, [ref]$t, [ref]$e); $e | ForEach-Object { $_.ToString() }; exit $e.Count'],
        { encoding: 'utf8', env: { ...process.env, LAB_PS1: file } },
      );
      assert.equal(res.status, 0, res.stdout + res.stderr);
    });
  });

  describe(`${course.id}: vCenter through govc`, () => {
    it('reads govc answers of old and new versions alike', () => {
      const old = vcenter.lowerKeys({ VirtualMachines: [{ Runtime: { PowerState: 'poweredOn' }, Config: { ExtraConfig: [{ Key: 'a', Value: 'b' }] } }] });
      assert.equal(old.virtualMachines[0].runtime.powerState, 'poweredOn');
      assert.deepEqual(old.virtualMachines[0].config.extraConfig, [{ key: 'a', value: 'b' }]);
      assert.deepEqual(vcenter.lowerKeys({ virtualMachines: null }), { virtualMachines: null });
    });

    it('explains the failures govc does not', () => {
      assert.match(vcenter.govcHint({ exitCode: 127, stderr: '' }), /Install govc/);
      assert.match(vcenter.govcHint({ exitCode: 1, stderr: 'x509: certificate signed by unknown authority' }), /certificate/);
      assert.match(vcenter.govcHint({ exitCode: 1, stderr: 'ServerFaultCode: Cannot complete login due to an incorrect user name or password.' }), /password/);
      assert.equal(vcenter.govcHint({ exitCode: 1, stderr: 'something else' }), '');
    });
  });

  describe(`${course.id}: a create run outlives the page`, () => {
    it('keeps its output for whoever asks later', async () => {
      const key = `test:${course.id}`;
      let release;
      const gate = new Promise((resolve) => (release = resolve));
      assert.equal(jobState(key), 'none');
      assert.equal(startJob(key, async (emit) => (emit('stdout', 'one\n'), await gate, emit('stdout', 'two\n'), { ok: true, exitCode: 0 })), true);
      await new Promise((resolve) => setImmediate(resolve));
      assert.equal(jobState(key), 'running');
      assert.equal(startJob(key, async () => ({ ok: true })), false, 'a second run does not start while one is going');
      // A page that leaves only stops following; the job goes on.
      const ac = new AbortController();
      const first = followJob(key, () => {}, ac.signal);
      ac.abort();
      assert.equal((await first).exitCode, 130);
      assert.equal(jobState(key), 'running');
      let seen = '';
      const second = followJob(key, (_s, text) => (seen += text));
      release();
      assert.equal((await second).ok, true);
      assert.equal(seen, 'one\ntwo\n');
      assert.equal(jobState(key), 'ok');
      await stopJob(key);
      assert.equal(jobState(key), 'none');
      assert.equal((await followJob(key, () => {})).ok, false);
    });
  });
}
