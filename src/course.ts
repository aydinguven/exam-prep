// The course the app is showing. Every course is a folder under courses/ with a course.json;
// nothing in src/ names a course.
//
// The course is the first part of the address (#/<course>/tasks) and is fixed for the life of the
// page: content and progress are loaded once for it. Switching course reloads the page.
import type { ActiveCourse, CourseManifest } from './content/types';

const manifests = import.meta.glob('../courses/*/course.json', { eager: true, import: 'default' }) as Record<
  string,
  CourseManifest
>;

export const courses: CourseManifest[] = Object.values(manifests).sort((a, b) => a.id.localeCompare(b.id));

const LAST_COURSE_KEY = 'exam-prep-last-course';
const byId = (id: string | null | undefined) => courses.find((c) => c.id === id) ?? null;

const hashCourseId = () => /^#\/([a-z][a-z0-9]*)(\/|$)/.exec(globalThis.location?.hash ?? '')?.[1] ?? null;

function resolve(): CourseManifest | null {
  // Tests load modules outside a browser and name the course this way.
  const forced = byId((globalThis as { __EXAM_PREP_COURSE__?: string }).__EXAM_PREP_COURSE__);
  if (forced) return forced;
  if (typeof location === 'undefined') return null;
  const fromHash = byId(hashCourseId());
  if (fromHash) {
    try {
      localStorage.setItem(LAST_COURSE_KEY, fromHash.id);
    } catch {
      // Storage blocked: the address still carries the course.
    }
    return fromHash;
  }
  // A bare address opens the course used last; anything else unknown shows the course list.
  if (location.hash === '' || location.hash === '#' || location.hash === '#/') {
    let last: CourseManifest | null = null;
    try {
      last = byId(localStorage.getItem(LAST_COURSE_KEY));
    } catch {
      last = null;
    }
    const only = last ?? (courses.length === 1 ? courses[0] : null);
    if (only) {
      history.replaceState(null, '', `#/${only.id}/`);
      return only;
    }
  }
  return null;
}

const resolved = resolve();

/** False when the address names no course: the app then shows the list of courses instead. */
export const hasCourse = resolved !== null;

const manifest: CourseManifest = resolved ?? courses[0];

/** 'none': lessons, cards and questions only. 'vm': lab machines over ssh. 'aws': the user's AWS account. */
export const labKind: 'none' | 'vm' | 'aws' =
  manifest.lab === false ? 'none' : (manifest.lab as { kind?: string }).kind === 'aws' ? 'aws' : 'vm';
/** True when the course has lab machines: cp1, the terminal, VM power and snapshots. */
export const hasLab = labKind === 'vm';
/** True when the course's tasks run in the user's AWS account. */
export const hasAwsLab = labKind === 'aws';
/** True when the course has practice tasks of either kind. */
export const hasTasks = labKind !== 'none';

const noVms = { ipCp1: '', ipW1: '', ipW2: '', idTemplate: '', idCp1: '', idW1: '', idW2: '' };

/** The active course. Only meaningful when hasCourse is true. */
export const course: ActiveCourse = {
  ...manifest,
  cli: { cmd: '', code: '', remoteLabDir: '', examTaskPrefix: '', sshKeys: [], ...manifest.cli },
  lab: hasLab ? (manifest.lab as ActiveCourse['lab']) : noVms,
  clusterGuide: manifest.clusterGuide ?? '',
};

/** What the exam is based on, as shown under the course name. */
export const examBasis = (c: CourseManifest) => c.exam.basis ?? `Kubernetes v${c.exam.k8sVersion}`;

/** The lab VMs' system and login. */
const osVariants = course.lab.os?.variants ?? [];
/** The name of the system chosen in Lab setup (its `os` value), or of the course's only one. */
export const osNameOf = (key?: string) =>
  (osVariants.find((v) => v.key === key) ?? osVariants[0])?.name ?? course.lab.os?.name ?? 'Ubuntu 24.04';
export const osName = osNameOf();
export const defaultOsKey = osVariants[0]?.key ?? '';
export const osUser = course.lab.os?.user ?? 'ubuntu';

/** What the three VMs are together: a Kubernetes cluster, or just machines. */
export const hasCluster = hasLab && course.kubernetes !== false;
export const labNoun = hasCluster ? 'cluster' : 'lab';

/** What the exam is made of: "hands-on tasks", or what the course says. */
export const examItems = course.exam.itemsLabel ?? 'hands-on tasks';

/** Command on cp1 and the tag of its result lines (`<CODE>1 <task> 101`). */
export const cmd = course.cli.cmd;
export const resultTag = `${course.cli.code}1`;
export const detailTag = `${course.cli.code}1D`;

/** Prefix of everything this course keeps in the browser, so courses never share progress. */
export const storagePrefix = course.id;

export const guideLabel = (id: string) => course.guides.find((g) => g.id === id)?.label ?? id;

/** Adds the course to a dev-server request; the server checks it against the course folders. */
export const labUrl = (path: string) => `${path}?course=${encodeURIComponent(course.id)}`;

export function switchCourse(id: string) {
  if (id === course.id && hasCourse) return;
  location.hash = `#/${id}/`;
  location.reload();
}

/** Opens the list of courses. */
export function leaveCourse() {
  location.hash = '#/courses';
  location.reload();
}

// The address changed to another course (back button, edited by hand): load that one.
if (typeof window !== 'undefined') {
  window.addEventListener('hashchange', () => {
    const id = hashCourseId();
    if ((byId(id)?.id ?? null) !== (hasCourse ? course.id : null)) location.reload();
  });
}
