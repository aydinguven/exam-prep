// Courses: everything the Node side knows about a course comes from here.
//
// A course is a folder under courses/ with a course.json manifest, its content (lessons, cards,
// exams, guide) and its lab (tasks, add-ons, course checks). The core never names a course.
//
// The lab scripts every course shares live in lab/ as templates with @@NAME@@ placeholders.
// assembleLab() fills them in and puts them together with the course's own lab files, which
// gives the self-contained folder that is copied to cp1 (and that the tests run against).
import { createHash } from 'node:crypto';
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
export const COURSE_ID_RE = /^[a-z][a-z0-9]{1,15}$/;

/** Core lab files: [template under lab/, name in the assembled folder]. `cmd` becomes the course's command name. */
const CORE_LAB_FILES = [
  ['trainer', 'cmd'],
  ['lib.sh', 'lib.sh'],
  ['install.sh', 'install.sh'],
  ['proxmox/create-lab.sh', 'proxmox/create-lab.sh'],
  ['proxmox/snap.sh', 'proxmox/snap.sh'],
];

/** Top-level files whose content decides whether cp1 is up to date. The CLI's `hash` command lists the same names. */
const hashedTopFiles = (course) => [course.cmd, 'lib.sh', 'install.sh', 'doctor.sh', 'install-course.sh'];

/**
 * The operating system of the lab VMs when a course names none (course.json "lab.os").
 * `images` holds the cloud image per format; a platform whose format is missing cannot create
 * this course's VMs and says so in its Check step.
 */
const DEFAULT_OS = {
  id: 'ubuntu',
  version: '24.04',
  name: 'Ubuntu 24.04',
  slug: 'ubuntu-2404',
  user: 'ubuntu',
  /** cloud-init's /etc/hosts template: /etc/cloud/templates/hosts.<family>.tmpl */
  hostsFamily: 'debian',
  images: {
    qcow2: 'https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img',
    ova: 'https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.ova',
    vmdk: 'https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.vmdk',
    vmdkSums: 'https://cloud-images.ubuntu.com/noble/current/SHA256SUMS',
  },
};

/**
 * The course with one of its systems chosen (course.json "lab.os.variants"), or the course as it
 * is when it offers no choice. An unknown or missing key gives the first variant, so a lab config
 * saved before the choice existed keeps working. `image` is the user's own image file or address
 * for a variant that has no public download ("ownImage").
 */
export function courseWithOs(course, key, image = '') {
  const variants = course.osVariants ?? [];
  if (!variants.length) return course;
  const v = variants.find((x) => x.key === key) ?? variants[0];
  const images = v.ownImage ? (image ? { qcow2: image } : {}) : { ...v.images };
  const os = { ...course.os, name: v.name, slug: v.slug, variant: v.key, ownImage: Boolean(v.ownImage), images };
  return { ...course, os, templateName: `${course.cmd}-${os.slug}` };
}

export function isCourseId(id) {
  return typeof id === 'string' && COURSE_ID_RE.test(id);
}

export function listCourseIds(root = ROOT) {
  const dir = join(root, 'courses');
  if (!existsSync(dir)) return [];
  return readdirSync(dir)
    .filter((id) => isCourseId(id) && existsSync(join(dir, id, 'course.json')))
    .sort();
}

/**
 * Reads courses/<id>/course.json and adds the names derived from it.
 * Throws when the id is not a course: callers pass ids that came from a request or the command line.
 */
export function loadCourse(id, root = ROOT) {
  if (!isCourseId(id) || !listCourseIds(root).includes(id)) {
    throw new Error(`Unknown course: ${String(id).slice(0, 40)}. Courses: ${listCourseIds(root).join(', ') || 'none'}`);
  }
  const dir = join(root, 'courses', id);
  const manifest = JSON.parse(readFileSync(join(dir, 'course.json'), 'utf8'));
  if (manifest.id !== id) throw new Error(`courses/${id}/course.json has id "${manifest.id}"`);
  // "lab": false is a course without a lab: lessons, cards and questions only.
  // "lab": { "kind": "aws" } is a lab in the user's own AWS account, driven by the AWS CLI on this PC.
  // Any other "lab" is lab machines (VMs) reached over ssh.
  const labKind = manifest.lab === false ? 'none' : manifest.lab?.kind === 'aws' ? 'aws' : 'vm';
  const hasLab = labKind === 'vm';
  const { cmd, code, remoteLabDir, examTaskPrefix, sshKeys = [] } = manifest.cli ?? {};
  const os = { ...DEFAULT_OS, ...manifest.lab?.os, images: manifest.lab?.os ? { ...manifest.lab.os.images } : DEFAULT_OS.images };
  delete os.variants;
  return courseWithOs({
    ...manifest,
    /** 'none', 'vm' (lab machines over ssh) or 'aws' (the user's AWS account) */
    labKind,
    /** true when the course has lab machines: everything about ssh, VMs and cp1 is for these only */
    hasLab,
    /** true when the course's tasks run in the user's AWS account */
    hasAwsLab: labKind === 'aws',
    /** true when the course has practice tasks of either kind */
    hasTasks: labKind !== 'none',
    lab: labKind === 'none' ? {} : manifest.lab,
    /** The lab VMs' operating system, image and login */
    os,
    /** The systems the user may choose between in Lab setup; empty when the course has one */
    osVariants: manifest.lab?.os?.variants ?? [],
    /** false for a course whose lab is plain machines without a Kubernetes cluster */
    kubernetes: manifest.kubernetes !== false,
    /** Sizes in GB of the empty extra disks every lab VM gets */
    extraDisks: (manifest.lab?.extraDisks ?? []).map(Number),
    root,
    dir,
    labDir: join(dir, 'lab'),
    tasksDir: join(dir, 'lab', 'tasks'),
    /** Command on cp1 */
    cmd,
    /** Upper-case tag of result lines: `<code>1 <task> 101` */
    code,
    /** Lab folder in the lab user's home on cp1 */
    remoteLabDir,
    examTaskPrefix,
    sshKeys,
    /** Working folder on the Proxmox host */
    pveDir: `/root/${cmd}-lab`,
    templateName: `${cmd}-${os.slug}`,
    /** Marks the VMs and snapshots this course made */
    labTag: `${cmd}-lab`,
    isExamTask: (taskId) => hasLab && new RegExp(`^${examTaskPrefix}[ab]-`).test(taskId),
  });
}

export const loadCourses = (root = ROOT) => listCourseIds(root).map((id) => loadCourse(id, root));

/** The courses that have lab machines. Everything about ssh, VMs and task scripts is for these only. */
export const loadLabCourses = (root = ROOT) => loadCourses(root).filter((c) => c.hasLab);

/** The courses whose tasks run in the user's AWS account. */
export const loadAwsCourses = (root = ROOT) => loadCourses(root).filter((c) => c.hasAwsLab);

/** The course named on the command line or in COURSE, or every course when neither is set. */
export function coursesFromArgs(argv = process.argv.slice(2), root = ROOT) {
  const named = argv.find((a) => listCourseIds(root).includes(a)) ?? process.env.COURSE;
  return named ? [loadCourse(named, root)] : loadCourses(root);
}

function tokens(course) {
  return {
    CMD: course.cmd,
    CODE: course.code,
    NAME: course.name,
    REMOTE_LAB_DIR: course.remoteLabDir,
    EXAM_PREFIX: course.examTaskPrefix,
    IP_CP1: course.lab.ipCp1,
    IP_W1: course.lab.ipW1,
    IP_W2: course.lab.ipW2,
    ID_TEMPLATE: course.lab.idTemplate,
    ID_CP1: course.lab.idCp1,
    ID_W1: course.lab.idW1,
    ID_W2: course.lab.idW2,
    LAB_USER: course.os.user,
    HOSTS_FAMILY: course.os.hostsFamily,
    OS_NAME: course.os.name,
    TEMPLATE: course.templateName,
    IMAGE_URL: course.os.images.qcow2 ?? '',
    IMAGE_FILE: (course.os.images.qcow2 ?? '').split('/').pop(),
    EXTRA_DISKS: course.extraDisks.join(' '),
  };
}

/** Which `#@@BEGIN <NAME>` ... `#@@END <NAME>` blocks of a template a course keeps. */
function blocks(course) {
  return {
    KUBERNETES: course.kubernetes,
    NOT_KUBERNETES: !course.kubernetes,
    EXTRA_DISKS: course.extraDisks.length > 0,
  };
}

/** Drops the marker lines, and with them the blocks this course does not use. */
function applyBlocks(text, course) {
  const keep = blocks(course);
  const out = [];
  let open = null;
  for (const line of text.split('\n')) {
    const m = /^#@@(BEGIN|END) ([A-Z_]+)$/.exec(line);
    if (!m) {
      if (!open || keep[open]) out.push(line);
    } else if (!(m[2] in keep)) throw new Error(`Unknown block ${m[2]} in a lab template`);
    else if (m[1] === 'BEGIN' && !open) open = m[2];
    else if (m[1] === 'END' && open === m[2]) open = null;
    else throw new Error(`Misplaced ${line} in a lab template`);
  }
  if (open) throw new Error(`Block ${open} is never closed in a lab template`);
  return out.join('\n');
}

/** Fills the @@NAME@@ placeholders of a core lab script. An unknown placeholder is an error. */
export function renderTemplate(text, course) {
  const values = tokens(course);
  return applyBlocks(text.replace(/\r\n/g, '\n'), course).replace(/@@([A-Z0-9_]+)@@/g, (all, name) => {
    if (!(name in values)) throw new Error(`Unknown placeholder ${all} in a lab template`);
    return values[name];
  });
}

/** The shared lab scripts with this course's names filled in: Map of relative path -> text. */
export function renderCoreLab(course) {
  const out = new Map();
  for (const [template, name] of CORE_LAB_FILES) {
    const rel = name === 'cmd' ? course.cmd : name;
    out.set(rel, renderTemplate(readFileSync(join(course.root, 'lab', template), 'utf8'), course));
  }
  return out;
}

/** One file of the assembled lab as text, wherever it comes from. null when the course has no such file. */
function labFileText(course, core, rel) {
  if (core.has(rel)) return core.get(rel);
  const abs = join(course.labDir, rel);
  return existsSync(abs) ? readFileSync(abs, 'utf8').replace(/\r\n/g, '\n') : null;
}

/** Hash of the scripts that run on cp1. `<cmd> hash` on cp1 prints the same value for the same files. */
export function computeLabHash(course) {
  const core = renderCoreLab(course);
  const h = createHash('sha256');
  const add = (rel) => {
    const text = labFileText(course, core, rel);
    if (text === null) return;
    h.update(rel + '\n');
    h.update(text);
  };
  for (const rel of hashedTopFiles(course)) add(rel);

  if (existsSync(course.tasksDir)) {
    const entries = [];
    for (const tid of readdirSync(course.tasksDir)) {
      const tpath = join(course.tasksDir, tid);
      if (!statSync(tpath).isDirectory()) continue;
      for (const f of readdirSync(tpath)) if (f.endsWith('.sh')) entries.push(`tasks/${tid}/${f}`);
    }
    entries.sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
    for (const rel of entries) add(rel);
  }
  return h.digest('hex').slice(0, 12);
}

export const assembledLabDir = (course) => join(course.root, 'build', 'lab', course.id);

/**
 * Writes the lab folder of a course to build/lab/<id>/: the course's own lab files plus the
 * shared scripts with its names filled in. This is the folder that goes to cp1.
 */
export function assembleLab(course, outDir = assembledLabDir(course)) {
  rmSync(outDir, { recursive: true, force: true });
  mkdirSync(outDir, { recursive: true });
  cpSync(course.labDir, outDir, { recursive: true });
  for (const [rel, text] of renderCoreLab(course)) {
    const abs = join(outDir, rel);
    if (existsSync(abs)) throw new Error(`courses/${course.id}/lab/${rel} would replace a shared lab script`);
    mkdirSync(dirname(abs), { recursive: true });
    writeFileSync(abs, text);
  }
  return outDir;
}

export function validateTaskId(course, id) {
  if (typeof id !== 'string' || !/^[a-z0-9-]+$/.test(id)) return false;
  return existsSync(join(course.tasksDir, id, 'task.md'));
}
