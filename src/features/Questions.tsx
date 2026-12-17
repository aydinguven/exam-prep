import { useEffect, useMemo, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { DOMAINS, competencyTitle } from '../content/curriculum';
import { lessons, questions } from '../content';
import type { Question } from '../content/types';
import { Markdown } from '../components/Markdown';
import { Bar, Difficulty, DomainTag, PageHeader } from '../components/ui';
import { correctCount, isCorrect, questionStatus } from '../lib/scoring';
import { getProgress, update, useProgress } from '../lib/store';

const selectWord = (n: number) => ['', 'one', 'TWO', 'THREE'][n] ?? String(n);

/** True when a key press belongs to a form field and is not a shortcut. */
const typing = (e: KeyboardEvent) => {
  const t = e.target as HTMLElement | null;
  return t instanceof HTMLSelectElement || t instanceof HTMLTextAreaElement || (t instanceof HTMLInputElement && t.type === 'text') || Boolean(t?.isContentEditable);
};

/**
 * One question with its options. `order` is the position of each option on screen (practice shuffles
 * them); `picked` and `onPick` always speak in the positions the question was written with.
 * With `revealed` the options show right and wrong, each with its reason, and cannot be changed.
 */
export function QuestionCard({
  question,
  picked,
  onPick,
  revealed = false,
  order,
  heading,
  aside,
}: {
  question: Question;
  picked: number[];
  onPick?: (next: number[]) => void;
  revealed?: boolean;
  order?: number[];
  heading?: string;
  aside?: React.ReactNode;
}) {
  const need = correctCount(question);
  const multi = need > 1;
  const shown = order ?? question.options.map((_, i) => i);

  const toggle = (i: number) => {
    if (!onPick || revealed) return;
    if (!multi) onPick([i]);
    else if (picked.includes(i)) onPick(picked.filter((x) => x !== i));
    else if (picked.length < need) onPick([...picked, i]);
  };

  // Keys 1-6 choose an option.
  useEffect(() => {
    if (!onPick || revealed) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.repeat || e.metaKey || e.ctrlKey || e.altKey || typing(e)) return;
      const at = Number(e.key) - 1;
      if (Number.isInteger(at) && at >= 0 && at < shown.length) {
        e.preventDefault();
        toggle(shown[at]);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  });

  return (
    <section className="card question">
      <div className="row-between">
        <h2>{heading ?? 'Question'}</h2>
        <span className="muted small">
          {aside}
          {multi ? `Select ${selectWord(need)}` : 'Select one'}
        </span>
      </div>
      <Markdown>{question.stem}</Markdown>
      <ul className="q-options" role={multi ? 'group' : 'radiogroup'} aria-label="Answers">
        {shown.map((i, at) => {
          const o = question.options[i];
          const on = picked.includes(i);
          const mark = !revealed ? '' : o.correct ? (on ? 'right' : 'missed') : on ? 'wrong' : '';
          return (
            <li key={i} className={`q-option ${on ? 'picked' : ''} ${mark}`}>
              <label>
                <input
                  type={multi ? 'checkbox' : 'radio'}
                  name={`q-${question.id}`}
                  checked={on}
                  disabled={revealed || !onPick || (multi && !on && picked.length >= need)}
                  onChange={() => toggle(i)}
                />
                <span className="q-letter">{String.fromCharCode(65 + at)}</span>
                <div className="q-text">
                  <Markdown>{o.text}</Markdown>
                  {revealed && (
                    <div className="q-why">
                      <strong className={o.correct ? 'good' : on ? 'bad' : 'muted'}>
                        {o.correct ? (on ? 'Correct.' : 'Correct, and you did not choose it.') : on ? 'Wrong.' : 'Not this one.'}
                      </strong>{' '}
                      <Markdown>{o.why}</Markdown>
                    </div>
                  )}
                </div>
              </label>
            </li>
          );
        })}
      </ul>
      {revealed && (
        <div className="q-explain">
          <h3>What to remember</h3>
          <Markdown>{question.explain}</Markdown>
          <p className="muted small">
            {competencyTitle(question.competency)}
            {lessons.some((l) => l.competency === question.competency) && (
              <>
                {' · '}
                <Link to={`/learn/${lessons.find((l) => l.competency === question.competency)!.id}`}>Lesson</Link>
              </>
            )}
            {question.docs.map((d) => (
              <span key={d.url}>
                {' · '}
                <a href={d.url} target="_blank" rel="noreferrer">
                  {d.label}
                </a>
              </span>
            ))}
          </p>
        </div>
      )}
    </section>
  );
}

const shuffled = <T,>(list: T[]) => {
  const out = [...list];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
};

type Which = 'open' | 'wrong' | 'all';

/** The questions of a practice set: never answered first, then answered wrong, then the rest, oldest answer first. */
function pickSet(pool: Question[], which: Which, size: number): Question[] {
  const state = getProgress().questions;
  const status = (q: Question) => questionStatus(state[q.id]);
  const last = (q: Question) => state[q.id]?.[state[q.id].length - 1]?.at ?? '';
  const fresh = shuffled(pool.filter((q) => status(q) === 'new'));
  const wrong = shuffled(pool.filter((q) => status(q) === 'partial'));
  const right = pool.filter((q) => status(q) === 'passed').sort((a, b) => last(a).localeCompare(last(b)));
  const list = which === 'wrong' ? wrong : which === 'open' ? [...fresh, ...wrong] : [...fresh, ...wrong, ...right];
  return list.slice(0, size);
}

interface Session {
  set: Question[];
  index: number;
  /** Option order on screen for the current question */
  order: number[];
  picked: number[];
  revealed: boolean;
  right: number;
}

const startAt = (set: Question[], index: number, right: number): Session => ({
  set,
  index,
  order: shuffled(set[index].options.map((_, i) => i)),
  picked: [],
  revealed: false,
  right,
});

export function QuestionsPage() {
  const p = useProgress();
  const [params, setParams] = useSearchParams();
  const topic = params.get('topic') ?? 'all';
  const [which, setWhich] = useState<Which>('open');
  const [size, setSize] = useState(10);
  const [session, setSession] = useState<Session | null>(null);
  const [summary, setSummary] = useState<{ right: number; of: number } | null>(null);

  const pool = useMemo(
    () => questions.filter((q) => topic === 'all' || q.domain === topic || q.competency === topic),
    [topic],
  );
  const count = (list: Question[], status: string) => list.filter((q) => questionStatus(p.questions[q.id]) === status).length;
  const available = which === 'wrong' ? count(pool, 'partial') : which === 'open' ? pool.length - count(pool, 'passed') : pool.length;

  const setTopic = (value: string) => {
    const next = new URLSearchParams(params);
    if (value === 'all') next.delete('topic');
    else next.set('topic', value);
    setParams(next, { replace: true });
  };

  const begin = (from: Question[] = pool) => {
    // A topic chosen by its name always starts: with what is open there, or else with a repeat.
    const set = pickSet(from, which, size).length || from === pool ? pickSet(from, which, size) : pickSet(from, 'all', size);
    if (!set.length) return;
    setSummary(null);
    setSession(startAt(set, 0, 0));
  };

  const current = session?.set[session.index];
  const need = current ? correctCount(current) : 0;

  const check = () => {
    if (!session || !current || session.picked.length !== need) return;
    const correct = isCorrect(current, session.picked);
    update((d) => void (d.questions[current.id] ??= []).push({ at: new Date().toISOString(), picked: session.picked, correct }));
    setSession({ ...session, revealed: true, right: session.right + (correct ? 1 : 0) });
  };

  const next = () => {
    if (!session) return;
    if (session.index + 1 < session.set.length) setSession(startAt(session.set, session.index + 1, session.right));
    else {
      setSummary({ right: session.right, of: session.set.length });
      setSession(null);
    }
    window.scrollTo(0, 0);
  };

  // Enter checks the answer, then moves on.
  useEffect(() => {
    if (!session) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Enter' || e.repeat || typing(e) || e.target instanceof HTMLButtonElement || e.target instanceof HTMLAnchorElement) return;
      e.preventDefault();
      if (session.revealed) next();
      else check();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  });

  if (session && current) {
    const answered = session.index + (session.revealed ? 1 : 0);
    return (
      <>
        <PageHeader
          title="Practice questions"
          sub={`Question ${session.index + 1} of ${session.set.length} · ${session.right} right so far`}
          actions={
            <button
              type="button"
              onClick={() => {
                setSummary(answered ? { right: session.right, of: answered } : null);
                setSession(null);
              }}
            >
              End set
            </button>
          }
        />
        <QuestionCard
          key={`${current.id}-${session.index}`}
          question={current}
          picked={session.picked}
          order={session.order}
          revealed={session.revealed}
          onPick={(picked) => setSession({ ...session, picked })}
          heading={`Question ${session.index + 1}`}
          aside={
            <>
              <DomainTag id={current.domain} /> <Difficulty level={current.difficulty} /> ·{' '}
            </>
          }
        />
        <div className="actions">
          {session.revealed ? (
            <button type="button" className="primary" onClick={next}>
              {session.index + 1 < session.set.length ? 'Next question (Enter)' : 'Finish set (Enter)'}
            </button>
          ) : (
            <button type="button" className="primary" disabled={session.picked.length !== need} onClick={check}>
              Check answer (Enter)
            </button>
          )}
          <span className="muted small">Keys 1 to {current.options.length} choose an answer.</span>
        </div>
      </>
    );
  }

  const right = count(questions, 'passed');
  return (
    <>
      <PageHeader
        title="Practice questions"
        sub={`${right} of ${questions.length} right at the last try. Each one is a scenario like the exam's, with the reason for every answer.`}
      />
      {summary && (
        <div className="notice">
          Set finished: <strong>{summary.right}</strong> of {summary.of} right. Questions you got wrong come back first in the next set.
        </div>
      )}
      <section className="card">
        <h2>Practice set</h2>
        <div className="filters">
          <label>
            Topic
            <select value={topic} onChange={(e) => setTopic(e.target.value)}>
              <option value="all">Everything</option>
              {DOMAINS.filter((d) => questions.some((q) => q.domain === d.id)).map((d) => (
                <optgroup key={d.id} label={d.title}>
                  <option value={d.id}>
                    All of {d.short}
                    {d.weight ? ` (${d.weight}%)` : ''}
                  </option>
                  {d.competencies
                    .filter((c) => questions.some((q) => q.competency === c.id))
                    .map((c) => (
                      <option key={c.id} value={c.id}>
                        {c.title}
                      </option>
                    ))}
                </optgroup>
              ))}
            </select>
          </label>
          <label>
            Questions
            <select value={which} onChange={(e) => setWhich(e.target.value as Which)}>
              <option value="open">New and wrong ones</option>
              <option value="wrong">Only the ones I got wrong</option>
              <option value="all">All, the oldest answers last</option>
            </select>
          </label>
          <label>
            Set size
            <select value={size} onChange={(e) => setSize(Number(e.target.value))}>
              {[5, 10, 20, 40].map((n) => (
                <option key={n} value={n}>
                  {n}
                </option>
              ))}
            </select>
          </label>
        </div>
        <div className="actions">
          <button type="button" className="primary" disabled={available === 0} onClick={() => begin()}>
            Start {Math.min(size, available)} question{Math.min(size, available) === 1 ? '' : 's'}
          </button>
          <span className="muted small">
            {available === 0
              ? which === 'all'
                ? 'No questions in this topic.'
                : 'Nothing open in this selection. Choose "All" to repeat questions.'
              : `${available} in this selection. The answer and the reason for each option show after every question.`}
          </span>
        </div>
      </section>
      {DOMAINS.map((d) => {
        const mine = questions.filter((q) => q.domain === d.id);
        if (!mine.length) return null;
        return (
          <section className="card" key={d.id}>
            <h2>
              {d.title} {d.weight > 0 && <span className="muted">· {d.weight}%</span>}
            </h2>
            <table className="plain">
              <tbody>
                {d.competencies.map((c) => {
                  const qs = mine.filter((q) => q.competency === c.id);
                  if (!qs.length) return null;
                  const ok = count(qs, 'passed');
                  const bad = count(qs, 'partial');
                  return (
                    <tr key={c.id}>
                      <td>
                        <button type="button" className="link" onClick={() => begin(qs)}>
                          {c.title}
                        </button>
                        <div className="muted small">
                          {ok}/{qs.length} right{bad > 0 && ` · ${bad} wrong at the last try`}
                        </div>
                      </td>
                      <td className="bar-cell">
                        <Bar value={ok / qs.length} tone={ok === qs.length ? 'good' : undefined} />
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </section>
        );
      })}
      {questions.length === 0 && <p className="muted">This course has no practice questions.</p>}
    </>
  );
}
