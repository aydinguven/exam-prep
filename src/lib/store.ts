import { useSyncExternalStore } from 'react';
import { course, storagePrefix } from '../course';

export interface TaskAttempt {
  at: string;
  /** One character per check: '1' passed, '0' failed */
  bits: string;
  seconds: number;
  solutionSeen: boolean;
  hintsUsed: number;
}

export interface CardState {
  /** Days until the next review */
  interval: number;
  ease: number;
  /** ISO date (yyyy-mm-dd) when the card is due */
  due: string;
  reps: number;
  lapses: number;
}

export interface ExamAttempt {
  at: string;
  seconds: number;
  /** taskId -> bits. In an exam made of questions: questionId -> '1' (right) or '0' */
  results: Record<string, string>;
  /** Exam made of questions: questionId -> the options that were chosen, by position */
  answers?: Record<string, number[]>;
  score: number;
}

export interface ExamRun {
  examId: string;
  startedAt: number;
  flagged: string[];
  done: string[];
  /** Exam made of questions: questionId -> the options chosen so far, by position */
  answers?: Record<string, number[]>;
}

/** One answer to a practice question. */
export interface QuestionAttempt {
  at: string;
  /** The options that were chosen, by position */
  picked: number[];
  correct: boolean;
}

/** Answers for the Lab setup wizard. Kept as strings because they are form fields. */
export interface LabSetupConfig {
  /** Where the lab VMs live: one of the platforms in scripts/platforms/. */
  platform: string;
  ipCp1: string;
  ipW1: string;
  ipW2: string;
  /** The other answers differ per platform; the dev server says which fields each one has. */
  [field: string]: string;
}

export const defaultLabSetup = (): LabSetupConfig => ({
  platform: 'proxmox',
  proxmoxHost: '',
  storage: 'local-lvm',
  bridge: 'vmbr0',
  gateway: '192.168.1.1',
  dns: '192.168.1.1',
  prefix: '24',
  // The form holds the lab's addresses and ids; its system and extra disks are not form fields.
  ...(Object.fromEntries(Object.entries(course.lab).filter(([, v]) => typeof v === 'string')) as Record<string, string>),
  ipCp1: course.lab.ipCp1,
  ipW1: course.lab.ipW1,
  ipW2: course.lab.ipW2,
  ...(course.lab.os?.variants?.length ? { os: course.lab.os.variants[0].key, osImage: '' } : {}),
});

/**
 * AWS lab settings. No keys: the AWS CLI on this PC holds the credentials of the profile, and
 * the app only names the profile. `account` is the account the user confirmed; every lab action
 * is refused when the profile reaches another one.
 */
export interface AwsLabSettings {
  profile: string;
  region: string;
  account: string;
  /** ISO time the user accepted that the lab costs money in their account; '' until then */
  costsAccepted: string;
  budgetEmail: string;
  budgetLimit: string;
  /** Every Region the lab has used, so the complete cleanup looks in all of them */
  regions: string[];
}

export const defaultAwsLab = (): AwsLabSettings => ({
  profile: '',
  region: 'us-east-1',
  account: '',
  costsAccepted: '',
  budgetEmail: '',
  budgetLimit: '10',
  regions: [],
});

/** A task whose setup ran and whose reset has not: its resources are probably still in the account. */
export interface AwsLiveTask {
  /** ISO time of the setup */
  at: string;
  region: string;
}

export interface Progress {
  version: 1;
  settings: { examDate: string; startDate: string; labHost: string; labSetup: LabSetupConfig; aws: AwsLabSettings };
  /** AWS labs: tasks with resources in the account, by task id */
  awsLive: Record<string, AwsLiveTask>;
  lessons: Record<string, string>;
  tasks: Record<string, TaskAttempt[]>;
  cards: Record<string, CardState>;
  /** Answers to practice questions, oldest first */
  questions: Record<string, QuestionAttempt[]>;
  exams: Record<string, ExamAttempt[]>;
  examRun: ExamRun | null;
  /** Free-form checklist ticks (lab setup steps, plan items) */
  ticks: Record<string, boolean>;
}

const KEY = `${storagePrefix}-trainer-progress-v1`;

export const todayISO = (d = new Date()) => {
  const z = new Date(d.getTime() - d.getTimezoneOffset() * 60000);
  return z.toISOString().slice(0, 10);
};

function empty(): Progress {
  return {
    version: 1,
    settings: { examDate: '', startDate: todayISO(), labHost: '', labSetup: defaultLabSetup(), aws: defaultAwsLab() },
    awsLive: {},
    lessons: {},
    tasks: {},
    cards: {},
    questions: {},
    exams: {},
    examRun: null,
    ticks: {},
  };
}

function mergeSettings(saved: Partial<Progress['settings']> | undefined): Progress['settings'] {
  const base = empty().settings;
  return { ...base, ...saved, labSetup: { ...base.labSetup, ...saved?.labSetup }, aws: { ...base.aws, ...saved?.aws } };
}

function load(): Progress {
  try {
    const text = localStorage.getItem(KEY);
    if (!text) return empty();
    const data = JSON.parse(text);
    if (data?.version !== 1) return empty();
    return { ...empty(), ...data, settings: mergeSettings(data.settings) };
  } catch {
    return empty();
  }
}

let state: Progress = load();
const listeners = new Set<() => void>();

function commit(next: Progress) {
  state = next;
  try {
    localStorage.setItem(KEY, JSON.stringify(state));
  } catch {
    // Storage full or blocked: keep working in memory.
  }
  listeners.forEach((l) => l());
}

export function update(fn: (draft: Progress) => void) {
  const draft: Progress = structuredClone(state);
  fn(draft);
  commit(draft);
}

export const getProgress = () => state;

export function useProgress(): Progress {
  return useSyncExternalStore(
    (cb) => {
      listeners.add(cb);
      return () => listeners.delete(cb);
    },
    () => state,
  );
}

export function exportProgress(): string {
  return JSON.stringify({ course: course.id, ...state }, null, 2);
}

export function importProgress(text: string): boolean {
  try {
    const data = JSON.parse(text);
    if (data?.version !== 1 || typeof data.tasks !== 'object') return false;
    // Exports name their course. Older ones (made before courses shared one app) do not, and are accepted.
    if (typeof data.course === 'string' && data.course !== course.id) return false;
    const { course: _course, ...rest } = data;
    commit({ ...empty(), ...rest, settings: mergeSettings(rest.settings) });
    return true;
  } catch {
    return false;
  }
}

export function resetProgress() {
  commit(empty());
}
