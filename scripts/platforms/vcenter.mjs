// VMware vCenter, driven with the govc command-line tool (github.com/vmware/govmomi) on this PC.
// govc is always started with an argument list and gets the login through its environment, so no
// answer from the form is ever parsed as a command and the password never appears on a command
// line. Not tried against a real vCenter yet: see the README.
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fieldReader, validateNetwork } from '../lab-provision.mjs';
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
  sleep,
  vmName,
  VM_KEYS,
  waitForSsh,
} from './common.mjs';
import { guestinfo } from './cloudinit.mjs';
import { NETWORK_FIELDS } from './fields.mjs';

export const meta = {
  id: 'vcenter',
  label: 'VMware vCenter',
  host: 'vCenter',
  intro:
    'Creates the three VMs through vCenter, using the govc tool on this PC (install it from github.com/vmware/govmomi and put govc on PATH). The Ubuntu image is imported once as a template and cloned.',
  fields: [
    { key: 'vcUrl', label: 'vCenter address', hint: 'vcenter.example.lan', wide: true },
    { key: 'vcUser', label: 'User name', hint: 'administrator@vsphere.local', wide: true },
    { key: 'vcDatastore', label: 'Datastore', hint: 'datastore1' },
    { key: 'vcNetwork', label: 'Port group', def: 'VM Network' },
    ...NETWORK_FIELDS,
    { key: 'vcDatacenter', label: 'Datacenter (empty: the only one)', advanced: true },
    { key: 'vcPool', label: 'Resource pool or cluster path (empty: default)', hint: '/DC/host/Cluster/Resources', advanced: true, wide: true },
    { key: 'vcFolder', label: 'VM folder (empty: default)', hint: '/DC/vm/lab', advanced: true, wide: true },
    { key: 'vcInsecure', label: 'Accept an untrusted certificate (yes/no)', def: 'no', advanced: true },
  ],
  advancedSummary: 'Datacenter, resource pool, folder, certificate and netmask',
  fieldsHint:
    'Pick three addresses your DHCP will not hand out, on the network of the port group. The password is kept by the dev server in memory only, until it stops.',
  required: ['vcUrl', 'vcUser', 'vcDatastore'],
  secret: { label: 'Password for vCenter' },
  steps: ['check', 'create', 'verify', 'connect'],
  image: 'ova',
  caps: { create: true, destroy: true, power: true, snapshots: true, template: true },
};

// The values reach govc as separate arguments or environment variables. These checks keep out
// what could still be misread there: a leading dash (an option) and control characters.
const NAME_RE = /^[^-\s\0-\x1f][^\0-\x1f]{0,199}$/;
const URL_RE = /^(https:\/\/)?[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?(:\d{1,5})?(\/sdk)?$/;

export function validate(raw, course) {
  const errors = {};
  const c = { course, platform: 'vcenter' };
  const str = fieldReader(raw);
  validateNetwork(str, c, errors);
  c.vcUrl = str('vcUrl');
  if (!URL_RE.test(c.vcUrl)) errors.vcUrl = 'Use the host name or address of vCenter, without user name or password.';
  for (const [k, required, what] of [
    ['vcUser', true, 'a user name'],
    ['vcDatastore', true, 'a datastore name'],
    ['vcNetwork', true, 'a port group name'],
    ['vcDatacenter', false, 'a datacenter name'],
    ['vcPool', false, 'a resource pool path'],
    ['vcFolder', false, 'a folder path'],
  ]) {
    c[k] = str(k);
    if (!c[k] ? required : !NAME_RE.test(c[k])) errors[k] = `Not ${what}.`;
  }
  c.vcInsecure = (str('vcInsecure') || 'no').toLowerCase();
  if (!['yes', 'no'].includes(c.vcInsecure)) errors.vcInsecure = 'Answer yes or no.';
  return { ok: Object.keys(errors).length === 0, errors, config: c };
}

/** govc's environment: where vCenter is and how to log in. */
export function govcEnv(c, secrets) {
  const env = {
    GOVC_URL: c.vcUrl,
    GOVC_USERNAME: c.vcUser,
    GOVC_PASSWORD: secrets?.password ?? '',
    GOVC_INSECURE: c.vcInsecure === 'yes' ? '1' : '0',
    GOVC_DATASTORE: c.vcDatastore,
    GOVC_NETWORK: c.vcNetwork,
  };
  if (c.vcDatacenter) env.GOVC_DATACENTER = c.vcDatacenter;
  if (c.vcPool) env.GOVC_RESOURCE_POOL = c.vcPool;
  if (c.vcFolder) env.GOVC_FOLDER = c.vcFolder;
  return env;
}

/** govc wrote UpperCamel JSON keys before v0.31 and lowerCamel since; read both as lowerCamel. */
export function lowerKeys(value) {
  if (Array.isArray(value)) return value.map(lowerKeys);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k[0].toLowerCase() + k.slice(1), lowerKeys(v)]));
  }
  return value;
}

const parseJson = (text) => {
  try {
    return text.trim() ? lowerKeys(JSON.parse(text)) : null;
  } catch {
    return undefined;
  }
};

const first = (text) => String(text).split(/\r?\n/).map((l) => l.trim()).find(Boolean) ?? '';

/** Extra words for errors govc's own message does not explain. */
export function govcHint(res) {
  const text = res.stderr;
  if (res.exitCode === 127) return 'Install govc (github.com/vmware/govmomi, Releases) and put it on PATH, then restart npm run dev.';
  if (/x509|certificate/i.test(text)) return 'vCenter\'s certificate is not trusted by this PC. Trust it, or answer yes to "Accept an untrusted certificate".';
  if (/incorrect user name or password|Cannot complete login|InvalidLogin/i.test(text)) return 'vCenter did not accept the user name and password. Enter the password again.';
  if (/no such host|dial tcp|i\/o timeout|connection refused/i.test(text)) return 'Could not reach vCenter. Check the address.';
  if (/default datacenter resolves to multiple/i.test(text)) return 'There is more than one datacenter: name one under the advanced settings.';
  return '';
}

function makeGovc(c, secrets, signal) {
  const env = govcEnv(c, secrets);
  return (args, { onChunk, timeoutMs = 120_000 } = {}) => runLocal('govc', args, { env, onChunk, signal, timeoutMs });
}

/** One VM as vCenter knows it: null when absent, undefined when the answer could not be read. */
async function vmInfo(govc, name) {
  const res = await govc(['vm.info', '-json', name]);
  if (!res.ok) return { error: first(res.stderr) || `govc exited with code ${res.exitCode}`, res };
  const data = parseJson(res.stdout);
  if (data === undefined) return { error: 'govc gave an answer that could not be read' };
  const list = data?.virtualMachines ?? [];
  if (list.length > 1) return { error: `more than one VM is called ${name}` };
  return { vm: list[0] ?? null };
}

const isMine = (vm, c) => String(vm?.config?.annotation ?? '').trim() === c.course.labTag;

function flattenSnapshots(tree, out = []) {
  for (const s of tree ?? []) {
    out.push({ name: s.name, time: Math.floor((Date.parse(s.createTime) || 0) / 1000) });
    flattenSnapshots(s.childSnapshotList, out);
  }
  return out;
}

export async function getState(course, c, signal, secrets) {
  const govc = makeGovc(c, secrets, signal);
  const about = await govc(['about', '-json'], { timeoutMs: 40_000 });
  if (!about.ok) {
    const hint = govcHint(about);
    return { reachable: false, error: `${about.stderr.trim() || `govc exited with code ${about.exitCode}`}${hint ? `\n${hint}` : ''}` };
  }
  const create = jobState(jobKey(course, c.platform));
  const creating = create === 'running';
  const names = { template: vmName(course, 'template'), ...Object.fromEntries(VM_KEYS.map((k) => [k, vmName(course, k)])) };
  const vms = blankVms(names, true);
  const perVm = {};
  await Promise.all(
    ['template', ...VM_KEYS].map(async (key) => {
      const vm = vms[key];
      const info = await vmInfo(govc, names[key]);
      if (info.error) {
        vm.detail = info.error;
        return;
      }
      if (!info.vm) {
        vm.status = 'missing';
        return;
      }
      vm.name = info.vm.name ?? '';
      const power = info.vm.runtime?.powerState;
      if (!isMine(info.vm, c)) {
        vm.status = 'foreign';
        vm.detail = `a VM called ${names[key]} exists that this lab did not make`;
      } else if (key === 'template') {
        vm.status = info.vm.config?.template ? 'present' : creating ? 'creating' : 'incomplete';
        if (vm.status === 'incomplete') vm.detail = 'imported, but never made a template';
      } else if (!(info.vm.config?.extraConfig ?? []).some((e) => e.key === 'guestinfo.metadata')) {
        vm.status = creating ? 'creating' : 'incomplete';
        vm.detail = creating ? 'being configured' : 'cloned, but its network settings were never applied';
      } else if (power === 'poweredOn') vm.status = 'running';
      else if (power === 'poweredOff') vm.status = creating ? 'creating' : 'stopped';
      else {
        vm.status = 'busy';
        vm.detail = `is ${power}`;
      }
      if (key !== 'template' && ['running', 'stopped', 'busy'].includes(vm.status)) {
        const tree = await govc(['snapshot.tree', '-vm', names[key], '-D', '-json']);
        const parsed = tree.ok ? parseJson(tree.stdout) : undefined;
        perVm[key] = parsed === undefined ? null : flattenSnapshots(parsed ?? []);
      }
    }),
  );
  const listed = VM_KEYS.filter((k) => k in perVm);
  const state = {
    reachable: true,
    host: c.vcUrl.replace(/^https:\/\//, ''),
    vms,
    snapshots: listed.some((k) => perVm[k] === null) ? null : listed.length === 3 ? mergeSnapshots(perVm) : [],
    create,
    confMismatch: false,
    hostConf: null,
    nodes: null,
    nodesError: '',
    raw: about.stdout,
  };
  if (vms.cp1.status === 'running') Object.assign(state, await readNodes(course, c, signal));
  return state;
}

/** Runs govc, shows what it prints, and stops the step with a readable error when it fails. */
function stepRunner(ctx) {
  const govc = makeGovc(ctx.c, ctx.secrets, ctx.signal);
  const run = async (args, timeoutMs) => {
    const res = await govc(args, { onChunk: ctx.out.pipe, timeoutMs });
    if (!res.ok) {
      const hint = govcHint(res);
      throw new Error(`govc ${args[0]} failed: ${first(res.stderr) || `exit ${res.exitCode}`}${hint ? `. ${hint}` : ''}`);
    }
    return res;
  };
  return { govc, run };
}

async function preflight(ctx) {
  const { c, out } = ctx;
  const { govc } = stepRunner(ctx);
  let fail = false;
  const ok = (t) => out.line(`  ok    ${t}`);
  const warn = (t) => out.line(`  warn  ${t}`);
  const bad = (t) => {
    out.line(`  FAIL  ${t}`);
    fail = true;
  };
  out.line(`Checking ${c.vcUrl} ...`);
  const about = await govc(['about', '-json'], { timeoutMs: 40_000 });
  if (!about.ok) {
    bad(`${first(about.stderr) || 'govc could not log in'}${govcHint(about) ? `. ${govcHint(about)}` : ''}`);
    out.line('Fix the FAIL lines above, then check again.');
    return out.done(false);
  }
  const info = parseJson(about.stdout)?.about ?? {};
  ok(`logged in to ${info.fullName ?? 'vSphere'}`);
  if (info.apiType && info.apiType !== 'VirtualCenter') {
    bad('this address is an ESXi host, not vCenter. Cloning a template needs vCenter: choose the ESXi platform instead.');
  }
  const ds = await govc(['datastore.info', c.vcDatastore]);
  if (ds.ok) ok(`datastore ${c.vcDatastore} exists`);
  else bad(`datastore ${c.vcDatastore}: ${first(ds.stderr) || 'not found'}`);
  const net = await govc(['ls', 'network']);
  if (!net.ok) warn(`could not list port groups: ${first(net.stderr)}`);
  else if (net.stdout.split(/\r?\n/).some((l) => l.trim().split('/').pop() === c.vcNetwork)) ok(`port group ${c.vcNetwork} exists`);
  else bad(`port group ${c.vcNetwork} not found. Available: ${net.stdout.split(/\r?\n/).map((l) => l.trim().split('/').pop()).filter(Boolean).join(', ') || 'none'}`);

  const tmpl = await vmInfo(govc, vmName(c.course, 'template'));
  if (tmpl.error) bad(`template: ${tmpl.error}`);
  else if (!tmpl.vm) ok(`template name ${vmName(c.course, 'template')} is free`);
  else if (isMine(tmpl.vm, c) && tmpl.vm.config?.template) ok('the template exists and will be reused');
  else bad(`a VM called ${vmName(c.course, 'template')} exists that is not this lab's template: rename or remove it`);
  for (const key of VM_KEYS) {
    const name = vmName(c.course, key);
    const got = await vmInfo(govc, name);
    if (got.error) bad(`${name}: ${got.error}`);
    else if (!got.vm) ok(`name ${name} is free for ${key}`);
    else if (!isMine(got.vm, c)) bad(`a VM called ${name} exists that this lab did not make: rename or remove it`);
    else if (got.vm.runtime?.powerState === 'poweredOn') warn(`VM ${name} already exists: it is kept, not recreated (only its lab ssh key and host names are refreshed)`);
    else bad(`VM ${name} exists but is not running: start it or remove it with Remove lab VMs on this page`);
  }
  out.line(fail ? 'Fix the FAIL lines above, then check again.' : 'Ready to create the lab.');
  return out.done(!fail);
}

async function create(ctx) {
  const { c, out, signal, pub } = ctx;
  const { govc, run } = stepRunner(ctx);
  const tag = c.course.labTag;
  const template = vmName(c.course, 'template');

  const tmpl = await vmInfo(govc, template);
  if (tmpl.error) return out.fail(`template: ${tmpl.error}`);
  if (tmpl.vm && !(isMine(tmpl.vm, c) && tmpl.vm.config?.template)) {
    return out.fail(`a VM called ${template} exists that is not this lab's template. Remove it (Remove lab VMs) or rename it.`);
  }
  if (tmpl.vm) out.line(`Template ${template} exists, reusing it.`);
  else {
    out.line(`Downloading ${c.course.os.name} cloud image ...`);
    out.line(`Creating template ${template} ...`);
    const dir = mkdtempSync(join(tmpdir(), 'lab-vc-'));
    try {
      const spec = join(dir, 'import.json');
      writeFileSync(
        spec,
        JSON.stringify({
          DiskProvisioning: 'thin',
          NetworkMapping: [{ Name: 'VM Network', Network: c.vcNetwork }],
          Annotation: tag,
          MarkAsTemplate: true,
          PowerOn: false,
          InjectOvfEnv: false,
          WaitForIP: false,
        }),
      );
      // vCenter must never boot the template: its first boot would use up the image's first-boot setup.
      await run(['import.ova', '-name', template, '-options', spec, c.course.os.images.ova], 40 * 60_000);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  }

  for (const key of VM_KEYS) {
    const name = vmName(c.course, key);
    const got = await vmInfo(govc, name);
    if (got.error) return out.fail(`${name}: ${got.error}`);
    if (got.vm && !isMine(got.vm, c)) return out.fail(`a VM called ${name} exists that this lab did not make.`);
    const configured = (got.vm?.config?.extraConfig ?? []).some((e) => e.key === 'guestinfo.metadata');
    if (got.vm && configured) {
      out.line(`VM ${name} (${key}) exists, leaving it alone.`);
      continue;
    }
    if (got.vm) return out.fail(`VM ${name} was cloned but never configured. Remove it with Remove lab VMs, then run this again.`);
    out.line(`Creating ${key} (${name}) at ${ipOf(c, key)} ...`);
    await run(['vm.clone', '-vm', template, '-on=false', '-c', '2', '-m', '4096', '-annotation', tag, name], 30 * 60_000);
    const disks = parseJson((await run(['device.info', '-vm', name, '-json', 'disk-*'])).stdout);
    const disk = disks?.devices?.[0]?.name;
    if (!disk) return out.fail(`could not find the disk of ${name} to grow it.`);
    await run(['vm.disk.change', '-vm', name, '-disk.name', disk, '-size', '30G']);
    // Set before the first start: the image only looks at these values on its first boot.
    await run(['vm.change', '-vm', name, ...Object.entries(guestinfo(c, key, pub.key)).flatMap(([k, v]) => ['-e', `${k}=${v}`])]);
    await run(['vm.power', '-on', name], 5 * 60_000);
    await runLocal('ssh-keygen', ['-R', ipOf(c, key)], { signal });
  }
  return (await waitForSsh(c, out, signal)) ?? prepareNodes(c, out, signal);
}

/** The lab's three VMs, each checked to be the lab's own right before it is touched. */
async function myVms(ctx, govc) {
  const list = [];
  let fail = false;
  for (const key of VM_KEYS) {
    const name = vmName(ctx.c.course, key);
    const got = await vmInfo(govc, name);
    if (got.error) ctx.out.line(`${key} (${name}): ${got.error}`);
    else if (!got.vm) ctx.out.line(`${key} (${name}): not there. Check Lab setup.`);
    else if (!isMine(got.vm, ctx.c)) ctx.out.line(`SKIPPED ${name}: its notes do not say ${ctx.c.course.labTag}, so it is not a lab VM.`);
    else {
      list.push({ key, name, on: got.vm.runtime?.powerState === 'poweredOn' });
      continue;
    }
    fail = true;
  }
  return { list, fail };
}

async function waitOff(govc, name, signal, seconds) {
  for (let i = 0; i < seconds / 5 && !signal?.aborted; i++) {
    const got = await vmInfo(govc, name);
    if (got.vm && got.vm.runtime?.powerState === 'poweredOff') return true;
    await sleep(5000, signal);
  }
  return false;
}

async function power(ctx, op) {
  const { out, signal } = ctx;
  const { govc, run } = stepRunner(ctx);
  const { list, fail } = await myVms(ctx, govc);
  if (op === 'on') {
    for (const vm of list) {
      if (vm.on) out.line(`${vm.key} (${vm.name}) is already running`);
      else {
        out.line(`Starting ${vm.key} (${vm.name}) ...`);
        await run(['vm.power', '-on', vm.name], 5 * 60_000);
        out.line(`  ${vm.key} started`);
      }
    }
    return out.done(!fail);
  }
  const results = await Promise.all(
    list.map(async (vm) => {
      if (!vm.on) return out.line(`${vm.key} (${vm.name}) is already off`), true;
      out.line(`Shutting down ${vm.key} (${vm.name}) ...`);
      // Ask the guest to stop cleanly; turn it off only when it has not done so after two minutes.
      const asked = await govc(['vm.power', '-s', vm.name]);
      if (!(asked.ok && (await waitOff(govc, vm.name, signal, 120)))) {
        const forced = await govc(['vm.power', '-off', '-force', vm.name]);
        if (!forced.ok) return out.line(`  FAILED to shut down ${vm.key} (${vm.name}): ${first(forced.stderr)}`), false;
      }
      return out.line(`  ${vm.key} is off`), true;
    }),
  );
  return out.done(!fail && results.every(Boolean));
}

async function snapshot(ctx, op, name, { keep = false }) {
  const { out } = ctx;
  const { govc, run } = stepRunner(ctx);
  const { list, fail } = await myVms(ctx, govc);
  if (fail) return out.line('Nothing was changed.'), out.done(false);
  const has = {};
  for (const vm of list) {
    const tree = await govc(['snapshot.tree', '-vm', vm.name, '-json']);
    const parsed = tree.ok ? parseJson(tree.stdout) : undefined;
    if (parsed === undefined) return out.fail(`could not list the snapshots of ${vm.name}. Nothing was changed.`);
    has[vm.key] = flattenSnapshots(parsed ?? []).some((s) => s.name === name);
  }
  if (op === 'save') {
    if (keep && list.every((vm) => has[vm.key])) return out.line(`Snapshot ${name} already exists; keeping it.`), out.done(true);
    const taken = list.find((vm) => has[vm.key]);
    if (taken) return out.line(`Snapshot ${name} already exists on ${taken.name}. Delete it first or pick another name.`), out.done(false);
    for (const vm of list) {
      out.line(`Snapshot ${name} of ${vm.name} ...`);
      await run(['snapshot.create', '-vm', vm.name, '-m=false', '-d', ctx.c.course.labTag, name], 10 * 60_000);
    }
    return out.line(`Saved ${name}.`), out.done(true);
  }
  if (op === 'restore') {
    const lacks = list.find((vm) => !has[vm.key]);
    if (lacks) return out.line(`${lacks.name} has no snapshot ${name}. Nothing was changed.`), out.done(false);
    for (const vm of list) {
      out.line(`Rolling ${vm.name} back to ${name} ...`);
      await run(['snapshot.revert', '-vm', vm.name, name], 10 * 60_000);
    }
    for (const vm of list) await govc(['vm.power', '-on', vm.name], { timeoutMs: 5 * 60_000 });
    out.line(`Restored ${name} and started the VMs. The cluster needs a minute or two before kubectl get nodes shows Ready.`);
    return out.done(true);
  }
  for (const vm of list) {
    if (!has[vm.key]) continue;
    out.line(`Deleting ${name} from ${vm.name} ...`);
    await run(['snapshot.remove', '-vm', vm.name, name], 10 * 60_000);
  }
  return out.line(`Deleted ${name}.`), out.done(true);
}

async function destroy(ctx, targets) {
  const { c, out } = ctx;
  const { govc } = stepRunner(ctx);
  let fail = false;
  for (const key of targets) {
    const name = vmName(c.course, key);
    const got = await vmInfo(govc, name);
    if (got.error) {
      out.line(`${key} (${name}): ${got.error}`);
      fail = true;
    } else if (!got.vm) out.line(`${key} (${name}): not there, nothing to remove`);
    else if (!isMine(got.vm, c)) {
      // Read again right before removing: only a VM carrying the lab's note is ever destroyed.
      out.line(`SKIPPED ${name}: its notes do not say ${c.course.labTag}, so it is not a lab VM`);
      fail = true;
    } else {
      out.line(`Removing ${key} (${name}) ...`);
      const res = await govc(['vm.destroy', name], { timeoutMs: 10 * 60_000 });
      if (res.ok) out.line('  removed');
      else {
        out.line(`  FAILED to remove ${name}: ${first(res.stderr)}`);
        fail = true;
      }
    }
  }
  if (!fail) out.line('Done.');
  return out.done(!fail);
}

/** A step that throws (govc failed) ends with the message in the form the progress view reads. */
const guarded = (fn) => async (ctx, ...rest) => {
  try {
    return await fn(ctx, ...rest);
  } catch (err) {
    return ctx.out.fail(err.message);
  }
};

export const driver = {
  meta,
  preflight: guarded(preflight),
  create: guarded(create),
  destroy: guarded(destroy),
  power: guarded(power),
  snapshot: guarded(snapshot),
};

export const runStep = (course, step, c, onChunk, signal, extras, secrets) =>
  runDriverStep(driver, course, step, c, onChunk, signal, extras, secrets);
