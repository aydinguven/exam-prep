/** A domain id of the active course, as listed in its course.json */
export type DomainId = string;

export interface Competency {
  id: string;
  title: string;
}

export interface Domain {
  id: DomainId;
  title: string;
  short: string;
  /** Exam weight in percent (0 for the pre-exam foundations track) */
  weight: number;
  competencies: Competency[];
}

/** One day of the study plan template. Fewer days are merged, more days add review. */
export interface PlanTemplateDay {
  title: string;
  /** Optional unique suffix for review items when titles repeat. */
  reviewId?: string;
  /** Lessons and tasks of these competencies */
  competencies?: string[];
  /** Lessons only: used before the cluster exists, when tasks cannot run yet */
  lessonsOnly?: string[];
  /** Tasks only: the tasks held back by lessonsOnly */
  tasksOnly?: string[];
  guides?: string[];
  exam?: string;
  review?: string;
}

/** courses/<id>/course.json: everything that makes one course different from another. */
export interface CourseManifest {
  /** Folder name under courses/, and the first part of the app's address */
  id: string;
  /** Shown in the sidebar */
  name: string;
  certification: string;
  curriculumNote: string;
  /** `k8sVersion` for Kubernetes courses; `basis` is what any other exam is based on ("RHEL 10") */
  exam: {
    k8sVersion?: string;
    basis?: string;
    minutes: number;
    passMark: number;
    tasksRange: string;
    /** What the exam is made of, after the number in tasksRange. Missing: "hands-on tasks" */
    itemsLabel?: string;
  };
  /** Missing in a course without a lab */
  cli?: Partial<CourseCli>;
  /**
   * Defaults of the Lab setup form: addresses and VM ids no other course uses. `false`: the course
   * has no lab. `{ kind: 'aws' }`: the tasks run in the user's own AWS account.
   */
  lab: CourseLab | AwsLab | false;
  /** false when the lab is plain machines, without a Kubernetes cluster */
  kubernetes?: boolean;
  /** True when building Kubernetes on the VMs is part of the course */
  userBuildsCluster: boolean;
  /** Guide that follows Lab setup. Missing in a course without a lab */
  clusterGuide?: string;
  /** Id of a course whose lab cluster this one can reuse */
  sharesLabWith?: string;
  /** `offline`: the exam has no internet, so the links are background reading only */
  docs: { hosts: string[]; allowed: string[]; offline?: boolean };
  /** Guide pages in the sidebar, in order */
  guides: { id: string; label: string }[];
  domains: Domain[];
  plan: { note: string; days: PlanTemplateDay[] };
}

/** A lab in the user's AWS account, driven by the AWS CLI on their PC. */
export interface AwsLab {
  kind: 'aws';
}

export interface CourseCli {
    /** Command on cp1 */
    cmd: string;
    /** Upper-case tag of result lines: <code>1 <task> <bits> */
    code: string;
    /** Lab folder in the lab user's home on cp1 */
    remoteLabDir: string;
    /** Mock exam tasks are <prefix>a-NN and <prefix>b-NN */
    examTaskPrefix: string;
    /** Lab-only ssh keys in ~/.ssh, tried in order */
    sshKeys: string[];
}

export interface CourseLab {
    ipCp1: string;
    ipW1: string;
    ipW2: string;
    idTemplate: string;
    idCp1: string;
    idW1: string;
    idW2: string;
    /** The lab VMs' system when it is not Ubuntu 24.04: see DEFAULT_OS in scripts/courses.mjs */
    os?: {
      id: string;
      version: string;
      /** Missing when the course offers a choice of systems: each variant has its own */
      name?: string;
      slug?: string;
      /** All the systems the lab runs on, for texts that name no single one */
      family?: string;
      user: string;
      /** True when the lab creates this login itself instead of using the image's own */
      ownUser?: boolean;
      hostsFamily?: string;
      images?: Record<string, string>;
      /** Systems the user chooses between in Lab setup; the first is the default */
      variants?: { key: string; name: string; slug: string; images?: Record<string, string>; ownImage?: boolean }[];
    };
    /** Sizes in GB of the empty extra disks every lab VM gets */
    extraDisks?: number[];
}

/** The active course as the app uses it: a course without a lab gets empty lab names, and `hasLab` is false. */
export type ActiveCourse = Omit<CourseManifest, 'cli' | 'lab' | 'clusterGuide'> & {
  cli: CourseCli;
  lab: CourseLab;
  clusterGuide: string;
};

/** Where a task is solved: a lab machine, or the user's AWS account */
export type HostName = 'cp1' | 'w1' | 'w2' | 'aws';

export interface DocLink {
  label: string;
  /** Must match one of docs.allowed in the course.json */
  url: string;
}

export interface Task {
  /** Matches the folder courses/<course>/lab/tasks/<id>/ */
  id: string;
  title: string;
  domain: DomainId;
  /** Competency id from the course.json */
  competency: string;
  /** Host the task tells you to ssh into, as in the exam */
  host: HostName;
  /** Time budget in minutes */
  minutes: number;
  difficulty: 1 | 2 | 3;
  kind: 'build' | 'troubleshoot';
  /** Exam-style task text (markdown) */
  prompt: string;
  /** Revealed one at a time */
  hints: string[];
  /** Model solution (markdown with fenced code) */
  solution: string;
  /** One entry per `check` line in the task's check.sh, same order */
  checks: string[];
  docs: DocLink[];
  /** True when the setup damages a node or the control plane: take a snapshot first */
  snapshot?: boolean;
  /** AWS labs: what the task's resources cost while they exist */
  cost?: string;
}

export interface Card {
  id: string;
  domain: DomainId;
  competency: string;
  /** What to produce from memory */
  front: string;
  /** The answer (markdown, usually a fenced command or YAML) */
  back: string;
}

export interface QuestionOption {
  /** Markdown */
  text: string;
  correct: boolean;
  /** Why this option is right or wrong in this scenario */
  why: string;
}

/** A multiple-choice (one correct option) or multiple-response (two or three) question. */
export interface Question {
  id: string;
  domain: DomainId;
  competency: string;
  difficulty: 1 | 2 | 3;
  /** Scenario and question (markdown) */
  stem: string;
  options: QuestionOption[];
  /** The rule to remember (markdown) */
  explain: string;
  docs: DocLink[];
}

export interface Exam {
  id: string;
  title: string;
  minutes: number;
  /** Ordered tasks with their point weights (sum to 100). Empty in an exam made of questions */
  tasks: { id: string; points: number }[];
  /** The questions of an exam made of questions, each worth the same. They are in no practice list */
  questions: Question[];
}

export interface Lesson {
  id: string;
  title: string;
  domain: DomainId;
  competency: string;
  order: number;
  minutes: number;
  body: string;
}
