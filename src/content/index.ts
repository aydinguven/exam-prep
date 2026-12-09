import { parse } from 'yaml';
import { course } from '../course';
import { DOMAINS } from './curriculum';
import type { Card, DomainId, Exam, Lesson, Task } from './types';

// Vite needs literal patterns, so every course is matched here and the active one is picked by path.
const mine = `/courses/${course.id}/`;
const raw = (glob: Record<string, unknown>) =>
  Object.fromEntries(Object.entries(glob).filter(([path]) => path.includes(mine))) as Record<string, string>;

const lessonFiles = raw(import.meta.glob('../../courses/*/lessons/*.md', { query: '?raw', import: 'default', eager: true }));
const guideFiles = raw(import.meta.glob('../../courses/*/guide/*.md', { query: '?raw', import: 'default', eager: true }));
const taskFiles = raw(import.meta.glob('../../courses/*/lab/tasks/*/task.md', { query: '?raw', import: 'default', eager: true }));
const cardFiles = raw(
  import.meta.glob(['../../courses/*/cards/*.yaml', '!../../courses/*/cards/_*.yaml'], { query: '?raw', import: 'default', eager: true }),
);
const examFiles = raw(import.meta.glob('../../courses/*/exams/*.yaml', { query: '?raw', import: 'default', eager: true }));

function splitFrontmatter(text: string): { data: Record<string, any>; body: string } {
  const m = /^---\r?\n([\s\S]*?)\r?\n---\r?\n?([\s\S]*)$/.exec(text);
  if (!m) return { data: {}, body: text };
  return { data: (parse(m[1]) as Record<string, any>) ?? {}, body: m[2] };
}

/** Splits markdown on headings of the given level, ignoring headings inside fenced code. */
export function splitSections(body: string, level: number): { title: string; text: string }[] {
  const marker = '#'.repeat(level) + ' ';
  const out: { title: string; text: string }[] = [];
  let current: { title: string; lines: string[] } | null = null;
  let inFence = false;
  for (const line of body.split(/\r?\n/)) {
    if (/^\s*(```|~~~)/.test(line)) inFence = !inFence;
    if (!inFence && line.startsWith(marker)) {
      if (current) out.push({ title: current.title, text: current.lines.join('\n').trim() });
      current = { title: line.slice(marker.length).trim(), lines: [] };
    } else if (current) {
      current.lines.push(line);
    }
  }
  if (current) out.push({ title: current.title, text: current.lines.join('\n').trim() });
  return out;
}

const competencyDomain = new Map<string, DomainId>();
for (const d of DOMAINS) for (const c of d.competencies) competencyDomain.set(c.id, d.id);

export const lessons: Lesson[] = Object.values(lessonFiles)
  .map((text) => {
    const { data, body } = splitFrontmatter(text);
    return {
      id: String(data.id),
      title: String(data.title),
      domain: data.domain as DomainId,
      competency: String(data.competency),
      order: Number(data.order ?? 99),
      minutes: Number(data.minutes ?? 20),
      body,
    };
  })
  .sort((a, b) => a.order - b.order);

export interface Guide {
  id: string;
  title: string;
  body: string;
}

export const guides: Guide[] = Object.entries(guideFiles).map(([path, text]) => {
  const { data, body } = splitFrontmatter(text);
  const id = path.split('/').pop()!.replace(/\.md$/, '');
  return { id: String(data.id ?? id), title: String(data.title ?? id), body };
});

function parseTask(text: string): Task {
  const { data, body } = splitFrontmatter(text);
  const sections = Object.fromEntries(splitSections(body, 2).map((s) => [s.title.toLowerCase(), s.text]));
  const hints = splitSections(sections['hints'] ?? '', 3).map((h) => h.text);
  const checks = (sections['checks'] ?? '')
    .split(/\r?\n/)
    .filter((l) => /^\s*[-*] /.test(l))
    .map((l) => l.replace(/^\s*[-*] /, '').trim());
  return {
    id: String(data.id),
    title: String(data.title),
    domain: data.domain as DomainId,
    competency: String(data.competency),
    host: data.host ?? 'cp1',
    minutes: Number(data.minutes ?? 8),
    difficulty: (Number(data.difficulty ?? 2) as 1 | 2 | 3),
    kind: data.kind === 'troubleshoot' ? 'troubleshoot' : 'build',
    prompt: sections['task'] ?? '',
    hints,
    solution: sections['solution'] ?? '',
    checks,
    docs: Array.isArray(data.docs) ? data.docs : [],
    snapshot: Boolean(data.snapshot),
  };
}

const allTasks: Task[] = Object.values(taskFiles)
  .map(parseTask)
  .sort((a, b) => a.id.localeCompare(b.id, 'en', { numeric: true }));

const examTaskRe = new RegExp(`^${course.cli.examTaskPrefix}[ab]-`);
export const isExamTask = (id: string) => examTaskRe.test(id);

/** Practice tasks (mock exam tasks are kept apart so they stay unseen). */
export const tasks: Task[] = allTasks.filter((t) => !isExamTask(t.id));
export const examTasks: Task[] = allTasks.filter((t) => isExamTask(t.id));

export const taskById = (id: string) => allTasks.find((t) => t.id === id);
export const lessonById = (id: string) => lessons.find((l) => l.id === id);
export const guideById = (id: string) => guides.find((g) => g.id === id);

export const cards: Card[] = Object.values(cardFiles).flatMap((text) => {
  const list = (parse(text) as any[]) ?? [];
  return list.map((c) => ({
    id: String(c.id),
    competency: String(c.competency),
    domain: competencyDomain.get(String(c.competency)) ?? 'foundations',
    front: String(c.front),
    back: String(c.back),
  }));
});

export const exams: Exam[] = Object.values(examFiles)
  .map((text) => parse(text) as Exam)
  .sort((a, b) => a.id.localeCompare(b.id));

export const examById = (id: string) => exams.find((e) => e.id === id);
