import type { CardState } from './store';
import { todayISO } from './store';

export type Grade = 'again' | 'hard' | 'good' | 'easy';

const addDays = (iso: string, days: number) => {
  const d = new Date(iso + 'T12:00:00');
  d.setDate(d.getDate() + days);
  return todayISO(d);
};

/** Small SM-2 style scheduler: failed cards return the same day, known cards space out. */
export function review(prev: CardState | undefined, grade: Grade, today = todayISO()): CardState {
  const s: CardState = prev ? { ...prev } : { interval: 0, ease: 2.3, due: today, reps: 0, lapses: 0 };
  if (grade === 'again') {
    return { ...s, interval: 0, ease: Math.max(1.3, s.ease - 0.2), due: today, reps: 0, lapses: s.lapses + 1 };
  }
  let interval: number;
  if (s.reps === 0) interval = grade === 'easy' ? 4 : grade === 'good' ? 2 : 1;
  else if (s.reps === 1) interval = grade === 'easy' ? 6 : grade === 'good' ? 4 : 2;
  else interval = Math.round(s.interval * (grade === 'hard' ? 1.2 : grade === 'good' ? s.ease : s.ease * 1.3));
  const ease = Math.max(1.3, s.ease + (grade === 'hard' ? -0.15 : grade === 'easy' ? 0.15 : 0));
  interval = Math.max(1, interval);
  return { interval, ease, due: addDays(today, interval), reps: s.reps + 1, lapses: s.lapses };
}

export const formatInterval = (days: number): string => (days <= 0 ? 'now' : `${days}d`);

export const isDue = (s: CardState | undefined, today = todayISO()) => !s || s.due <= today;
