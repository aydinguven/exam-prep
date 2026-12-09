import { EXAM_DOMAINS } from '../content/curriculum';
import { lessons, tasks, taskById } from '../content';
import type { DomainId, Exam } from '../content/types';
import type { Progress, TaskAttempt } from './store';

export const bitsRatio = (bits: string, expectedLength?: number) => {
  if (!bits) return 0;
  const ones = [...bits].filter((b) => b === '1').length;
  const denom = expectedLength && expectedLength > bits.length ? expectedLength : bits.length;
  return ones / denom;
};

/** An attempt made after reading the solution counts half: it proves less. */
export const attemptScore = (a: TaskAttempt) => bitsRatio(a.bits) * (a.solutionSeen ? 0.5 : 1);

export const bestScore = (attempts: TaskAttempt[] | undefined) =>
  attempts?.length ? Math.max(...attempts.map(attemptScore)) : 0;

export type TaskStatus = 'new' | 'partial' | 'passed';

export const taskStatus = (attempts: TaskAttempt[] | undefined): TaskStatus => {
  if (!attempts?.length) return 'new';
  return attempts.some((a) => bitsRatio(a.bits) === 1 && !a.solutionSeen) ? 'passed' : 'partial';
};

export interface DomainReadiness {
  id: DomainId;
  lessonsDone: number;
  lessonsTotal: number;
  tasksPassed: number;
  tasksTotal: number;
  /** 0..1 */
  readiness: number;
}

export function domainReadiness(p: Progress, id: DomainId): DomainReadiness {
  const ls = lessons.filter((l) => l.domain === id);
  const ts = tasks.filter((t) => t.domain === id);
  const lessonsDone = ls.filter((l) => p.lessons[l.id]).length;
  const tasksPassed = ts.filter((t) => taskStatus(p.tasks[t.id]) === 'passed').length;
  const taskAvg = ts.length ? ts.reduce((sum, t) => sum + bestScore(p.tasks[t.id]), 0) / ts.length : 0;
  const lessonFrac = ls.length ? lessonsDone / ls.length : 0;
  return {
    id,
    lessonsDone,
    lessonsTotal: ls.length,
    tasksPassed,
    tasksTotal: ts.length,
    readiness: 0.2 * lessonFrac + 0.8 * taskAvg,
  };
}

/** Readiness across the five exam domains, weighted like the exam. 0..1 */
export function overallReadiness(p: Progress): number {
  return EXAM_DOMAINS.reduce((sum, d) => sum + (d.weight / 100) * domainReadiness(p, d.id).readiness, 0);
}

export interface ExamScore {
  score: number;
  byDomain: { id: DomainId; earned: number; possible: number }[];
  byTask: { id: string; points: number; ratio: number }[];
}

export function scoreExam(exam: Exam, results: Record<string, string>): ExamScore {
  const byTask = exam.tasks.map((t) => ({
    id: t.id,
    points: t.points,
    ratio: bitsRatio(results[t.id] ?? '', taskById(t.id)?.checks.length),
  }));
  const total = exam.tasks.reduce((s, t) => s + t.points, 0) || 1;
  const earned = byTask.reduce((s, t) => s + t.points * t.ratio, 0);
  const byDomain = EXAM_DOMAINS.map((d) => {
    const mine = byTask.filter((t) => taskById(t.id)?.domain === d.id);
    return {
      id: d.id,
      earned: mine.reduce((s, t) => s + t.points * t.ratio, 0),
      possible: mine.reduce((s, t) => s + t.points, 0),
    };
  });
  return { score: (earned / total) * 100, byDomain, byTask };
}
