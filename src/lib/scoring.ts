import { hasAwsLab } from '../course';
import { EXAM_DOMAINS } from '../content/curriculum';
import { lessons, questions, tasks, taskById } from '../content';
import type { DomainId, Exam, Question } from '../content/types';
import type { Progress, QuestionAttempt, TaskAttempt } from './store';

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

/** True when exactly the correct options are chosen. A multiple-response question gives no partial credit, as in the exam. */
export const isCorrect = (q: Question, picked: number[] | undefined) => {
  if (!picked) return false;
  const want = q.options.flatMap((o, i) => (o.correct ? [i] : []));
  return want.length === picked.length && want.every((i) => picked.includes(i));
};

export const correctCount = (q: Question) => q.options.filter((o) => o.correct).length;

/**
 * A practice question counts by its latest answer: 'passed' when that was right.
 * An old right answer followed by a wrong one is not knowledge.
 */
export const questionStatus = (attempts: QuestionAttempt[] | undefined): TaskStatus => {
  if (!attempts?.length) return 'new';
  return attempts[attempts.length - 1].correct ? 'passed' : 'partial';
};

export interface DomainReadiness {
  id: DomainId;
  lessonsDone: number;
  lessonsTotal: number;
  tasksPassed: number;
  tasksTotal: number;
  questionsRight: number;
  questionsTotal: number;
  /** 0..1 */
  readiness: number;
}

export function domainReadiness(p: Progress, id: DomainId): DomainReadiness {
  const ls = lessons.filter((l) => l.domain === id);
  const ts = tasks.filter((t) => t.domain === id);
  const lessonsDone = ls.filter((l) => p.lessons[l.id]).length;
  const tasksPassed = ts.filter((t) => taskStatus(p.tasks[t.id]) === 'passed').length;
  const qs = questions.filter((q) => q.domain === id);
  const questionsRight = qs.filter((q) => questionStatus(p.questions[q.id]) === 'passed').length;
  // Practice is tasks and questions together, each task and each question counting the same.
  // AWS lab tasks cost money and are optional, so they do not count: readiness then comes from the questions.
  const counted = hasAwsLab ? [] : ts;
  const practiceSum = counted.reduce((sum, t) => sum + bestScore(p.tasks[t.id]), 0) + questionsRight;
  const practiceAvg = counted.length + qs.length ? practiceSum / (counted.length + qs.length) : 0;
  const lessonFrac = ls.length ? lessonsDone / ls.length : 0;
  return {
    id,
    lessonsDone,
    lessonsTotal: ls.length,
    tasksPassed,
    tasksTotal: ts.length,
    questionsRight,
    questionsTotal: qs.length,
    readiness: 0.2 * lessonFrac + 0.8 * practiceAvg,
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

/** The results of an exam made of questions: questionId -> '1' or '0'. An unanswered question is wrong. */
export function gradeAnswers(exam: Exam, answers: Record<string, number[]>): Record<string, string> {
  return Object.fromEntries(exam.questions.map((q) => [q.id, isCorrect(q, answers[q.id]) ? '1' : '0']));
}

function scoreQuestionExam(exam: Exam, results: Record<string, string>): ExamScore {
  const each = 100 / (exam.questions.length || 1);
  const byTask = exam.questions.map((q) => ({ id: q.id, points: each, ratio: results[q.id] === '1' ? 1 : 0 }));
  const byDomain = EXAM_DOMAINS.map((d) => {
    const mine = exam.questions.filter((q) => q.domain === d.id);
    return { id: d.id, earned: mine.filter((q) => results[q.id] === '1').length, possible: mine.length };
  });
  const right = byTask.filter((t) => t.ratio === 1).length;
  return { score: (right / (exam.questions.length || 1)) * 100, byDomain, byTask };
}

export function scoreExam(exam: Exam, results: Record<string, string>): ExamScore {
  if (exam.questions.length) return scoreQuestionExam(exam, results);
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
