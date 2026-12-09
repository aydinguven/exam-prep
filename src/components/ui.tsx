import type { ReactNode } from 'react';
import type { DomainId } from '../content/types';
import { domainById } from '../content/curriculum';
import type { TaskStatus } from '../lib/scoring';

export function Bar({ value, tone }: { value: number; tone?: 'good' | 'warn' | 'bad' }) {
  const pct = Math.round(Math.max(0, Math.min(1, value)) * 100);
  return (
    <div className="bar" role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
      <div className={`bar-fill ${tone ?? ''}`} style={{ width: `${pct}%` }} />
    </div>
  );
}

export function DomainTag({ id }: { id: DomainId }) {
  return <span className={`tag domain-${id}`}>{domainById(id).short}</span>;
}

export function StatusDot({ status }: { status: TaskStatus | 'done' }) {
  const label = { new: 'Not started', partial: 'Attempted', passed: 'Passed', done: 'Done' }[status];
  return <span className={`dot dot-${status}`} title={label} aria-label={label} />;
}

export function Difficulty({ level }: { level: 1 | 2 | 3 }) {
  return <span className="muted">{['Easy', 'Medium', 'Hard'][level - 1]}</span>;
}

export function PageHeader({ title, sub, actions }: { title: string; sub?: ReactNode; actions?: ReactNode }) {
  return (
    <header className="page-header">
      <div>
        <h1>{title}</h1>
        {sub && <p className="muted">{sub}</p>}
      </div>
      {actions && <div className="actions">{actions}</div>}
    </header>
  );
}

export const formatClock = (seconds: number) => {
  const s = Math.max(0, Math.floor(seconds));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  const mm = String(m).padStart(h ? 2 : 1, '0');
  return `${h ? `${h}:` : ''}${mm}:${String(sec).padStart(2, '0')}`;
};

export const formatDate = (iso: string) =>
  new Date(iso + 'T12:00:00').toLocaleDateString(undefined, { weekday: 'short', day: 'numeric', month: 'short' });
