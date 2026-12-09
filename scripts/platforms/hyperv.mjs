// Hyper-V on the PC that runs the app. The work is done by hyperv.ps1 next to this file, run with
// Windows PowerShell; this file only validates the answers, hands them over in a JSON file and
// reads what the script prints. Not tried against a real Hyper-V host yet: see the README.
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { fieldReader, validateNetwork } from '../lab-provision.mjs';
import {
  blankVms,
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
import { noCloudSeed } from './cloudinit.mjs';
import { NETWORK_FIELDS } from './fields.mjs';

const SCRIPT = join(dirname(fileURLToPath(import.meta.url)), 'hyperv.ps1');

export const meta = {
  id: 'hyperv',
  label: 'Hyper-V on this PC',
  host: 'Hyper-V on this PC',
  intro:
    'Creates the three VMs in Hyper-V on the PC that runs this app. Needs Hyper-V enabled (Windows Pro or Server), qemu-img.exe on PATH to convert the Ubuntu image, and npm run dev started from an elevated PowerShell.',
  fields: [
    { key: 'hvSwitch', label: 'Virtual switch', hint: 'an external switch on your LAN', wide: true },
    ...NETWORK_FIELDS,
    { key: 'hvPath', label: 'Folder for the VMs (empty: Hyper-V default)', hint: 'D:\\Hyper-V', advanced: true, wide: true },
  ],
  advancedSummary: 'Netmask and VM folder (defaults fit most installs)',
  fieldsHint:
    'Pick three addresses your router\'s DHCP will not hand out. The switch must put the VMs on the network of those addresses: an external switch does. Get-VMSwitch lists yours.',
  required: ['hvSwitch'],
  secret: null,
  steps: ['check', 'create', 'verify', 'connect'],
  image: 'qcow2',
  imageHint: 'C:\\Users\\you\\Downloads\\rhel-10-x86_64-kvm.qcow2 (a file on this PC)',
  caps: { create: true, destroy: true, power: true, snapshots: true, template: true, extraDisks: true },
};

// Both values only ever travel inside a JSON file, so these checks are about typing mistakes.
const SWITCH_RE = /^[^\r\n\0"]{1,80}$/;
const PATH_RE = /^[A-Za-z]:\\[^<>:"|?*\r\n\0]{0,180}$/;

export function validate(raw, course) {
  const errors = {};
  const c = { course, platform: 'hyperv' };
  const str = fieldReader(raw);
  validateNetwork(str, c, errors);
  c.hvSwitch = str('hvSwitch');
  if (!SWITCH_RE.test(c.hvSwitch)) errors.hvSwitch = 'Name a virtual switch (Get-VMSwitch lists them).';
  c.hvPath = str('hvPath').replace(/[\\/]+$/, '');
  if (c.hvPath && !PATH_RE.test(c.hvPath)) errors.hvPath = 'Use a full path such as D:\\Hyper-V, or leave it empty.';
  return { ok: Object.keys(errors).length === 0, errors, config: c };
}

const baseName = (course) => `${course.templateName}.vhdx`;

/** What hyperv.ps1 reads. `extra` adds the values one action needs. */
export function scriptParams(c, extra = {}) {
  return {
    tag: c.course.labTag,
    dir: c.hvPath,
    baseName: baseName(c.course),
    switch: c.hvSwitch,
    gateway: c.gateway,
    names: Object.fromEntries(VM_KEYS.map((k) => [k, vmName(c.course, k)])),
    ips: { cp1: c.ipCp1, w1: c.ipW1, w2: c.ipW2 },
    osName: c.course.os.name,
    imageUrl: c.course.os.images.qcow2 ?? '',
    extraDisks: c.course.extraDisks,
    ...extra,
  };
}

async function runScript(c, action, extra, { onChunk, signal, timeoutMs = 120_000 } = {}) {
  if (process.platform !== 'win32') {
    const msg = 'Hyper-V can only be used when the app runs on Windows.\n';
    onChunk?.('stderr', msg);
    return { ok: false, exitCode: 1, stdout: '', stderr: msg };
  }
  const dir = mkdtempSync(join(tmpdir(), 'lab-hv-'));
  const file = join(dir, 'params.json');
  try {
    writeFileSync(file, JSON.stringify(scriptParams(c, extra)));
    return await runLocal(
      'powershell.exe',
      ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', SCRIPT, '-Action', action, '-ParamsFile', file],
      { onChunk, signal, timeoutMs },
    );
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

/** Turns the script's STATE line into what the app shows. */
export function parseState(stdout, c, create) {
  const line = /^STATE (.+)$/m.exec(String(stdout));
  let data = null;
  try {
    data = line ? JSON.parse(line[1]) : null;
  } catch {
    // Left as null: reported as unreadable below.
  }
  if (!data) return { reachable: false, error: 'Hyper-V gave no answer that could be read.', raw: String(stdout) };
  if (!data.hyperv) return { reachable: false, error: 'Hyper-V is not enabled on this PC.' };
  const creating = create === 'running';
  const vms = blankVms({ template: data.baseName, ...scriptParams(c).names }, true);
  vms.template.status = data.base ? 'present' : 'missing';
  const perVm = {};
  for (const key of VM_KEYS) {
    const vm = vms[key];
    const got = data.vms?.[key];
    if (!got) continue;
    if (!got.exists) vm.status = 'missing';
    else if (!got.mine) {
      vm.status = 'foreign';
      vm.detail = `a VM called ${vm.id} exists that this lab did not make`;
    } else if (got.state === 'Running') vm.status = 'running';
    else if (got.state === 'Off') vm.status = creating ? 'creating' : 'stopped';
    else {
      vm.status = 'busy';
      vm.detail = `is ${got.state}`;
    }
    if (['running', 'stopped', 'busy'].includes(vm.status)) {
      perVm[key] = Array.isArray(got.snapshots) ? got.snapshots : got.snapshots ? [got.snapshots] : [];
    }
  }
  const all = VM_KEYS.every((k) => perVm[k]);
  return {
    reachable: true,
    host: data.host || 'this PC',
    vms,
    snapshots: all ? mergeSnapshots(perVm) : [],
    create,
    confMismatch: false,
    hostConf: null,
    nodes: null,
    nodesError: '',
    raw: String(stdout),
  };
}

export async function getState(course, c, signal) {
  const res = await runScript(c, 'state', {}, { signal, timeoutMs: 60_000 });
  if (!res.ok) return { reachable: false, error: (res.stdout + res.stderr).trim() || `powershell exited with code ${res.exitCode}` };
  const state = parseState(res.stdout, c, jobState(jobKey(course, c.platform)));
  if (state.reachable && state.vms.cp1.status === 'running') Object.assign(state, await readNodes(course, c, signal));
  return state;
}

const step = (c, action, extra, { out, signal }, timeoutMs) =>
  runScript(c, action, extra, { onChunk: out.pipe, signal, timeoutMs }).then((res) => out.done(res.ok, res.exitCode));

async function create(ctx) {
  const { c, out, signal, pub } = ctx;
  const seeds = Object.fromEntries(VM_KEYS.map((k) => [k, noCloudSeed(c, k, pub.key)]));
  const made = await runScript(
    c,
    'create',
    { seeds },
    { onChunk: out.pipe, signal, timeoutMs: 40 * 60_000 },
  );
  if (!made.ok) return out.done(false, made.exitCode);
  // A VM made just now has a new host key; this PC may remember the one of an earlier VM at that address.
  for (const key of VM_KEYS) {
    if (made.stdout.includes(`Creating ${key} (`)) await runLocal('ssh-keygen', ['-R', c[`ip${key[0].toUpperCase()}${key.slice(1)}`]], { signal });
  }
  return (await waitForSsh(c, out, signal)) ?? prepareNodes(c, out, signal);
}

export const driver = {
  meta,
  preflight: (ctx) => step(ctx.c, 'preflight', {}, ctx, 120_000),
  create,
  destroy: (ctx, targets) => step(ctx.c, 'destroy', { targets }, ctx, 10 * 60_000),
  power: (ctx, op) => step(ctx.c, 'power', { op }, ctx, 20 * 60_000),
  snapshot: (ctx, op, name, { keep = false }) => step(ctx.c, 'snapshot', { op, snapshot: name, keep }, ctx, 15 * 60_000),
};

export const runStep = (course, stepName, c, onChunk, signal, extras, secrets) =>
  runDriverStep(driver, course, stepName, c, onChunk, signal, extras, secrets);
