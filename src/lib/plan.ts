import { course, hasAwsLab } from '../course';
import { competencyTitle } from '../content/curriculum';
import type { PlanTemplateDay } from '../content/types';
import { exams, guides, lessons, questions, tasks } from '../content';
import { todayISO } from './store';

const taskLabel = hasAwsLab ? 'AWS lab (optional, costs money): ' : 'Task: ';

export type PlanItem =
  | { type: 'lesson'; id: string; label: string }
  | { type: 'task'; id: string; label: string }
  /** The practice questions of one competency */
  | { type: 'questions'; id: string; label: string; competency: string }
  | { type: 'guide'; id: string; label: string }
  | { type: 'exam'; id: string; label: string }
  | { type: 'cards'; id: string; label: string }
  | { type: 'review'; id: string; label: string };

export interface PlanDay {
  index: number;
  date: string;
  title: string;
  items: PlanItem[];
}

type TemplateDay = PlanTemplateDay;

/** Study days in order, from the course.json. Fewer days are merged, more days add review. */
const TEMPLATE: TemplateDay[] = course.plan.days;

export const TEMPLATE_DAYS = TEMPLATE.length;

const addDays = (iso: string, days: number) => {
  const d = new Date(iso + 'T12:00:00');
  d.setDate(d.getDate() + days);
  return todayISO(d);
};

export const daysBetween = (a: string, b: string) =>
  Math.round((new Date(b + 'T12:00:00').getTime() - new Date(a + 'T12:00:00').getTime()) / 86400000);

function itemsFor(t: TemplateDay): PlanItem[] {
  const items: PlanItem[] = [];
  for (const g of t.guides ?? []) {
    const guide = guides.find((x) => x.id === g);
    if (guide) items.push({ type: 'guide', id: g, label: guide.title });
  }
  for (const c of t.lessonsOnly ?? []) {
    for (const l of lessons.filter((x) => x.competency === c)) {
      items.push({ type: 'lesson', id: l.id, label: `Lesson: ${l.title}` });
    }
  }
  for (const c of t.competencies ?? []) {
    for (const l of lessons.filter((x) => x.competency === c)) {
      items.push({ type: 'lesson', id: l.id, label: `Lesson: ${l.title}` });
    }
    for (const task of tasks.filter((x) => x.competency === c)) {
      items.push({ type: 'task', id: task.id, label: `${taskLabel}${task.title}` });
    }
    const qs = questions.filter((x) => x.competency === c);
    if (qs.length) {
      items.push({ type: 'questions', id: `questions-${c}`, label: `Questions: ${competencyTitle(c)} (${qs.length})`, competency: c });
    }
    if (!lessons.some((x) => x.competency === c) && !tasks.some((x) => x.competency === c) && !qs.length) {
      items.push({ type: 'review', id: `todo-${c}`, label: competencyTitle(c) });
    }
  }
  for (const c of t.tasksOnly ?? []) {
    for (const task of tasks.filter((x) => x.competency === c)) {
      items.push({ type: 'task', id: task.id, label: `${taskLabel}${task.title}` });
    }
  }
  if (t.exam) {
    const exam = exams.find((e) => e.id === t.exam);
    items.push({ type: 'exam', id: t.exam, label: exam ? exam.title : 'Mock exam' });
  }
  if (t.review) items.push({ type: 'review', id: `review-${t.reviewId ?? t.title}`, label: t.review });
  return items;
}

/**
 * Lays the template over the days from start to exam date (inclusive).
 * With fewer days than the template has, neighbouring template days share a calendar day.
 */
export function buildPlan(startDate: string, examDate: string): PlanDay[] {
  const span = Math.max(1, daysBetween(startDate, examDate) + 1);
  const n = TEMPLATE.length;
  const buckets: PlanDay[] = [];
  if (span >= n) {
    const extra = span - n;
    // Extra days go in as review before the final light-review day.
    for (let i = 0; i < span; i++) {
      let t: TemplateDay;
      if (i < n - 2) t = TEMPLATE[i];
      else if (i < n - 2 + extra)
        t = {
          title: 'Extra practice',
          reviewId: `extra-${i - (n - 2) + 1}`,
          review: `Clear open ${tasks.length ? 'tasks' : 'questions'} in your weakest domain and review due speed cards.`,
        };
      else t = TEMPLATE[i - extra];
      buckets.push({ index: i, date: addDays(startDate, i), title: t.title, items: itemsFor(t) });
    }
  } else {
    for (let i = 0; i < span; i++) {
      const from = Math.floor((i * n) / span);
      const to = Math.floor(((i + 1) * n) / span);
      const slice = TEMPLATE.slice(from, Math.max(to, from + 1));
      buckets.push({
        index: i,
        date: addDays(startDate, i),
        title: slice.map((s) => s.title).join(' + '),
        items: slice.flatMap(itemsFor),
      });
    }
  }
  for (const day of buckets) {
    // Merged days can list the same guide twice.
    const seen = new Set<string>();
    day.items = day.items.filter((x) => !seen.has(x.id) && Boolean(seen.add(x.id)));
    if (day.items.length && !day.items.some((x) => x.type === 'exam')) {
      day.items.push({ type: 'cards', id: `cards-${day.date}`, label: 'Speed cards: review everything due' });
    }
  }
  return buckets;
}
