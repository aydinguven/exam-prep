// The lab platforms: where the three lab VMs live and how the app reaches them. Each platform is
// one file here exporting `meta` (its form fields and what it can do), `validate`, `getState` and
// `runStep`. The wizard, the power control and the dev-server bridge only talk to this file.
import { courseWithOs } from '../courses.mjs';
import * as esxi from './esxi.mjs';
import * as hyperv from './hyperv.mjs';
import * as proxmox from './proxmox.mjs';
import * as standalone from './standalone.mjs';
import * as vcenter from './vcenter.mjs';

const DRIVERS = { proxmox, vcenter, esxi, hyperv, standalone };

export const PLATFORM_IDS = Object.keys(DRIVERS);
export const DEFAULT_PLATFORM = 'proxmox';

/** Settings saved before platforms existed have no `platform`: they are Proxmox settings. */
export const platformIdOf = (raw) =>
  typeof raw?.platform === 'string' && raw.platform ? raw.platform : DEFAULT_PLATFORM;

export const driverOf = (id) => (Object.hasOwn(DRIVERS, id) ? DRIVERS[id] : null);

/** Returns { ok, errors: { field: message }, config }; the config names its platform and course. */
export function validateLabConfig(raw, course) {
  const driver = driverOf(platformIdOf(raw));
  if (!driver) return { ok: false, errors: { platform: 'Unknown platform.' }, config: null };
  const picked = pickOs(raw, course, driver);
  const res = driver.validate(raw, picked.course);
  if (res.config) Object.assign(res.config, { os: picked.os, osImage: picked.image });
  if (!picked.error) return res;
  return { ...res, ok: false, errors: { ...res.errors, osImage: picked.error } };
}

// The user's own image: a file on the machine that creates the VMs, or a plain web address.
// It ends up inside bash and PowerShell scripts, so only harmless characters pass.
const OS_IMAGE_RE =
  /^(https?:\/\/[A-Za-z0-9.-]+(:\d+)?\/[A-Za-z0-9._~\/+-]+|\/[A-Za-z0-9._\/+-]+|[A-Za-z]:\\[A-Za-z0-9._ \\+-]+)\.qcow2$/;

/** The course with the system the form chose. `config.course` of every driver is this. */
function pickOs(raw, course, driver) {
  const variants = course.osVariants ?? [];
  if (!variants.length) return { course, os: '', image: '', error: '' };
  const v = variants.find((x) => x.key === raw?.os) ?? variants[0];
  const typed = typeof raw?.osImage === 'string' ? raw.osImage.trim() : '';
  const wanted = v.ownImage && driver.meta.caps.create ? typed : '';
  const valid = !wanted || (wanted.length <= 300 && OS_IMAGE_RE.test(wanted));
  return {
    course: courseWithOs(course, v.key, valid ? wanted : ''),
    os: v.key,
    image: valid ? wanted : '',
    error: valid ? '' : 'Give the full path of a .qcow2 file, or an http(s) address ending in .qcow2, without quotes or spaces in a Linux path.',
  };
}

/** The System choice and, for a system without a public download, where its image is. */
function osFields(course, meta) {
  const variants = course.osVariants ?? [];
  if (!variants.length) return [];
  const fields = [{ key: 'os', label: 'System', def: variants[0].key, options: variants.map((v) => ({ value: v.key, label: v.name })) }];
  const own = variants.filter((v) => v.ownImage);
  if (own.length && meta.caps.create && meta.image === 'qcow2') {
    fields.push({
      key: 'osImage',
      label: `${own.map((v) => v.name).join(' / ')} image (.qcow2)`,
      hint: meta.imageHint ?? '/path/to/image.qcow2',
      def: '',
      wide: true,
      showFor: { key: 'os', values: own.map((v) => v.key) },
    });
  }
  return fields;
}

// ---- Passwords --------------------------------------------------------------
// Kept in this process only, per course and platform: never written to disk, never sent back to
// the browser, gone when the dev server stops. Drivers get them as `secrets.password`.

const secrets = new Map();
const secretKey = (course, platform) => `${course.id}:${platform}`;

export function setSecret(course, platform, password) {
  const driver = driverOf(platform);
  if (!driver?.meta.secret) throw new Error('This platform takes no password.');
  if (typeof password !== 'string' || password.length > 512 || /[\r\n\0]/.test(password)) throw new Error('Not a usable password.');
  if (password) secrets.set(secretKey(course, platform), password);
  else secrets.delete(secretKey(course, platform));
}

export const hasSecret = (course, platform) => secrets.has(secretKey(course, platform));
const secretsFor = (course, platform) => ({ password: secrets.get(secretKey(course, platform)) ?? '' });

/** A platform that cannot work without its password says so before anything is run. */
function missingSecret(course, driver) {
  const s = driver.meta.secret;
  return s && !s.optional && !hasSecret(course, driver.meta.id) ? `Needed first: ${s.label}. Enter it in Lab setup.` : '';
}

// ---- What the bridge calls --------------------------------------------------

const IMAGE_KIND = { qcow2: 'qcow2 cloud image', ova: 'OVA (VMware appliance)', vmdk: 'VMware disk (vmdk)' };

/** Why this platform cannot create this course's VMs, or '' when it can (or never creates any). */
export function createBlocker(course, driver) {
  const { meta } = driver;
  if (!meta.caps.create) return '';
  const others = 'Use a platform that can, or create three machines yourself and choose "My own machines".';
  if (meta.image === 'qcow2' && course.os.ownImage && !course.os.images?.qcow2) {
    return `${course.os.name} has no public download. Get its KVM guest image (.qcow2) from your Red Hat account, put it on ${meta.host}, and enter its path in Lab setup.`;
  }
  if (meta.image && !course.os.images?.[meta.image]) {
    return `${course.os.name} is not published as ${IMAGE_KIND[meta.image]}, so ${meta.label} cannot create this course's VMs. ${others}`;
  }
  if (course.extraDisks.length && !meta.caps.extraDisks) {
    return `This course needs ${course.extraDisks.length} empty extra disk(s) on every VM, which ${meta.label} does not add. ${others}`;
  }
  return '';
}

/** Field lists and abilities of every platform, with this course's defaults filled in. */
export function platformsMeta(course) {
  return PLATFORM_IDS.map((id) => {
    const { meta } = DRIVERS[id];
    return {
      ...meta,
      intro: meta.intro.split('Ubuntu 24.04').join(course.os.name).split('Ubuntu image').join(`${course.os.name} image`),
      fields: [
        ...osFields(course, meta),
        ...meta.fields.map((f) => ({ ...f, def: f.key === 'labUser' ? course.os.user : f.def ?? course.lab?.[f.key] ?? '' })),
      ],
      blocked: createBlocker(course, DRIVERS[id]),
      /** The same per system, with the user's own image taken as given (the Check step looks for it) */
      blockedByOs: Object.fromEntries(
        (course.osVariants ?? []).map((v) => [v.key, createBlocker(courseWithOs(course, v.key, '/given.qcow2'), DRIVERS[id])]),
      ),
      hasSecret: hasSecret(course, id),
    };
  });
}

export async function getLabState(course, rawConfig, signal) {
  const { ok, errors, config } = validateLabConfig(rawConfig, course);
  if (!ok) return { reachable: false, error: 'Some settings need fixing.', fields: errors };
  const driver = driverOf(config.platform);
  const missing = missingSecret(course, driver);
  if (missing) return { reachable: false, error: missing, needsSecret: true };
  return driver.getState(config.course, config, signal, secretsFor(course, config.platform));
}

/** `config` must come from validateLabConfig. */
export async function runLabStep(baseCourse, step, config, onChunk, signal, extras) {
  // The course with the system chosen in the form (see pickOs).
  const course = config.course ?? baseCourse;
  const driver = driverOf(config.platform);
  if (!driver.meta.steps.includes('verify') && (step === 'verify' || step === 'snapshot')) {
    throw new Error(`${driver.meta.label} has no ${step} step.`);
  }
  const missing = missingSecret(course, driver);
  if (missing) throw new Error(missing);
  const held = secretsFor(course, config.platform);
  // Should a tool ever echo the password in an error, it still does not reach the page.
  const hide = (text) => (held.password ? String(text).split(held.password).join('***') : text);
  const blocked = createBlocker(course, driver);
  if (blocked && step === 'create') {
    onChunk?.('stderr', `ERROR: ${blocked}\n`);
    return { ok: false, exitCode: 1, stdout: '', stderr: `ERROR: ${blocked}\n` };
  }
  const result = await driver.runStep(course, step, config, (stream, text) => onChunk?.(stream, hide(text)), signal, extras, held);
  if (blocked && step === 'preflight') {
    onChunk?.('stdout', `  FAIL  ${blocked}\n`);
    return { ...result, ok: false, exitCode: result.exitCode || 1, stdout: hide(result.stdout ?? '') + `  FAIL  ${blocked}\n`, stderr: hide(result.stderr ?? '') };
  }
  return { ...result, stdout: hide(result.stdout ?? ''), stderr: hide(result.stderr ?? '') };
}
