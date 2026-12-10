import { useCallback, useEffect, useMemo, useState } from 'react';
import { DOMAINS } from '../content/curriculum';
import { hasLab } from '../course';
import { cards } from '../content';
import { Markdown } from '../components/Markdown';
import { DomainTag, PageHeader } from '../components/ui';
import { formatInterval, isDue, review, type Grade } from '../lib/srs';
import { getProgress, update, useProgress } from '../lib/store';

export function CardsPage() {
  const p = useProgress();
  const [domain, setDomain] = useState('all');
  const [queue, setQueue] = useState<string[] | null>(null);
  const [shown, setShown] = useState(false);
  const [reviewed, setReviewed] = useState(0);

  const pool = useMemo(() => cards.filter((c) => domain === 'all' || c.domain === domain), [domain]);
  const dueCount = pool.filter((c) => isDue(p.cards[c.id])).length;
  const learned = pool.filter((c) => (p.cards[c.id]?.reps ?? 0) >= 2).length;

  const begin = (all: boolean) => {
    const state = getProgress().cards;
    const ids = pool.filter((c) => all || isDue(state[c.id])).map((c) => c.id);
    // New cards in file order (it follows the lessons), due reviews shuffled in front.
    const seen = ids.filter((id) => state[id]).sort(() => Math.random() - 0.5);
    const fresh = ids.filter((id) => !state[id]);
    setQueue([...seen, ...fresh].slice(0, 30));
    setShown(false);
    setReviewed(0);
  };

  const current = queue?.length ? cards.find((c) => c.id === queue[0]) : undefined;

  const grade = useCallback(
    (g: Grade) => {
      if (!current || !queue) return;
      update((d) => void (d.cards[current.id] = review(d.cards[current.id], g)));
      const rest = queue.slice(1);
      // A failed card comes back a few cards later in the same session.
      if (g === 'again') rest.splice(Math.min(3, rest.length), 0, current.id);
      setQueue(rest);
      setShown(false);
      setReviewed((r) => r + 1);
    },
    [current, queue],
  );

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.repeat || e.metaKey || e.ctrlKey || e.altKey) return;
      if (!current) return;
      const target = e.target as HTMLElement | null;
      if (
        target instanceof HTMLInputElement ||
        target instanceof HTMLSelectElement ||
        target instanceof HTMLTextAreaElement ||
        target?.isContentEditable
      ) {
        return;
      }
      if (!shown && (e.key === ' ' || e.key === 'Enter')) {
        if (target instanceof HTMLButtonElement || target instanceof HTMLAnchorElement) return;
        e.preventDefault();
        setShown(true);
      } else if (shown && ['1', '2', '3', '4'].includes(e.key)) {
        grade((['again', 'hard', 'good', 'easy'] as Grade[])[Number(e.key) - 1]);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [current, shown, grade]);

  if (queue && current) {
    const hint = (g: Grade) => formatInterval(review(p.cards[current.id], g).interval);
    return (
      <>
        <PageHeader
          title="Speed cards"
          sub={`${queue.length} left in this session`}
          actions={
            <button type="button" onClick={() => setQueue(null)}>
              End session
            </button>
          }
        />
        <section className="card flashcard">
          <DomainTag id={current.domain} />
          <p className="front">{current.front}</p>
          {shown ? (
            <>
              <div className="back">
                <Markdown>{current.back}</Markdown>
              </div>
              <p className="muted small">How well did you know it? (keys 1-4)</p>
              <div className="grades">
                <button type="button" onClick={() => grade('again')}>
                  1 · Did not know ({hint('again')})
                </button>
                <button type="button" onClick={() => grade('hard')}>
                  2 · Slow ({hint('hard')})
                </button>
                <button type="button" className="primary" onClick={() => grade('good')}>
                  3 · Knew it ({hint('good')})
                </button>
                <button type="button" onClick={() => grade('easy')}>
                  4 · Instant ({hint('easy')})
                </button>
              </div>
            </>
          ) : (
            <>
              <p className="muted">{hasLab ? 'Say it or type it in a terminal first, then reveal.' : 'Say the answer first, then reveal.'}</p>
              <button type="button" className="primary" onClick={() => setShown(true)}>
                Show answer (space)
              </button>
            </>
          )}
        </section>
      </>
    );
  }

  return (
    <>
      <PageHeader
        title="Speed cards"
        sub={
          hasLab
            ? 'Commands and YAML you should produce without the docs. Cards you miss come back sooner.'
            : 'Facts and decisions you should know without thinking. Cards you miss come back sooner.'
        }
      />
      {queue && (
        <div className="notice">Session finished: {reviewed} cards reviewed.</div>
      )}
      <section className="card">
        <div className="filters">
          <label>
            Domain
            <select value={domain} onChange={(e) => setDomain(e.target.value)}>
              <option value="all">All</option>
              {DOMAINS.filter((d) => cards.some((c) => c.domain === d.id)).map((d) => (
                <option key={d.id} value={d.id}>
                  {d.short}
                </option>
              ))}
            </select>
          </label>
        </div>
        <p>
          <strong>{dueCount}</strong> due now · {learned} of {pool.length} learned
        </p>
        <div className="actions">
          <button type="button" className="primary" disabled={dueCount === 0} onClick={() => begin(false)}>
            Review due cards
          </button>
          <button type="button" disabled={pool.length === 0} onClick={() => begin(true)}>
            Practise all in this selection
          </button>
        </div>
        <p className="muted small">Sessions are capped at 30 cards. New cards count as due.</p>
      </section>
    </>
  );
}
