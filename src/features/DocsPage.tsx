import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { lessons, questions, tasks } from '../content';
import { ALLOWED_DOC_HOSTS, DOMAINS } from '../content/curriculum';
import { course, hasLab } from '../course';
import { PageHeader } from '../components/ui';

interface DocEntry {
  url: string;
  label: string;
  /** Lesson that points at this page, if any */
  lesson?: string;
  /** Practice tasks that point at this page */
  tasks: string[];
}

/** The page without its #section, so two links into one page count as one. */
const pageOf = (url: string) => url.split('#')[0].replace(/\/$/, '');

/**
 * Every official page the course's lessons and practice tasks point at, per competency.
 * Mock exam tasks are left out so their topics stay unseen.
 */
function buildIndex(): Map<string, DocEntry[]> {
  const allowed = course.docs.allowed.map((r) => new RegExp(r));
  const byCompetency = new Map<string, Map<string, DocEntry>>();
  const add = (competency: string, url: string, label: string, from: { lesson?: string; task?: string }) => {
    if (!allowed.some((r) => r.test(url))) return;
    const pages = byCompetency.get(competency) ?? new Map<string, DocEntry>();
    byCompetency.set(competency, pages);
    const key = pageOf(url);
    const entry = pages.get(key) ?? { url, label, tasks: [] };
    pages.set(key, entry);
    if (from.lesson) entry.lesson = from.lesson;
    if (from.task && !entry.tasks.includes(from.task)) entry.tasks.push(from.task);
  };
  for (const l of lessons) {
    for (const [, label, url] of l.body.matchAll(/\[([^\]]+)\]\((https?:\/\/[^)\s]+)\)/g)) add(l.competency, url, label, { lesson: l.id });
  }
  for (const t of tasks) for (const d of t.docs) add(t.competency, d.url, d.label, { task: t.id });
  for (const q of questions) for (const d of q.docs) add(q.competency, d.url, d.label, {});
  return new Map([...byCompetency].map(([c, pages]) => [c, [...pages.values()].sort((a, b) => a.label.localeCompare(b.label))]));
}

export function DocsPage() {
  const index = useMemo(buildIndex, []);
  const [query, setQuery] = useState('');
  const q = query.trim().toLowerCase();
  const total = [...index.values()].reduce((n, list) => n + list.length, 0);
  const matches = (e: DocEntry) => !q || e.label.toLowerCase().includes(q) || e.url.toLowerCase().includes(q);

  return (
    <>
      <PageHeader
        title="Official docs"
        sub={
          !hasLab
            ? `${total} pages of official documentation behind the lessons and questions. The exam gives you no documentation, so read them now.`
            : course.docs.offline
            ? `${total} pages of official documentation behind the lessons and tasks. The exam has no internet, so read them now; in the exam you have the man pages and the documentation on the machines.`
            : `${total} pages of the official documentation, by competency. These sites are open in the exam, so learn where things are.`
        }
      />
      <section className="card">
        <h2>{course.docs.offline ? 'Where these come from' : 'Sites you may open in the exam'}</h2>
        <ul className="rows">
          {ALLOWED_DOC_HOSTS.map((h) => (
            <li key={h}>
              <a href={`https://${h}/`} target="_blank" rel="noreferrer">
                {h}
              </a>
            </li>
          ))}
        </ul>
        {!course.docs.offline && (
          <p className="muted small">
            Practise the way you will work in the exam: one extra tab, the site's own search box, and the page's examples
            copied and edited. Knowing which page holds an example is faster than remembering the example.
          </p>
        )}
      </section>
      <div className="filters">
        <label>
          Find a page
          <input type="text" value={query} onChange={(e) => setQuery(e.target.value)} placeholder={hasLab ? 'rbac, ingress, volume ...' : 'Type a word ...'} />
        </label>
      </div>
      {DOMAINS.map((d) => {
        const groups = d.competencies
          .map((c) => ({ c, list: (index.get(c.id) ?? []).filter(matches) }))
          .filter((g) => g.list.length > 0);
        if (!groups.length) return null;
        return (
          <section className="card" key={d.id}>
            <h2>
              {d.title} {d.weight > 0 && <span className="muted">· {d.weight}%</span>}
            </h2>
            {groups.map(({ c, list }) => (
              <div key={c.id}>
                <h3>{c.title}</h3>
                <ul className="rows">
                  {list.map((e) => (
                    <li key={e.url}>
                      <a href={e.url} target="_blank" rel="noreferrer">
                        {e.label}
                      </a>
                      <span className="muted small">
                        {e.lesson && <Link to={`/learn/${e.lesson}`}>lesson</Link>}
                        {e.lesson && e.tasks.length > 0 && ' · '}
                        {e.tasks.map((t, i) => (
                          <span key={t}>
                            {i > 0 && ', '}
                            <Link to={`/tasks/${t}`}>{t}</Link>
                          </span>
                        ))}
                      </span>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </section>
        );
      })}
      {q && ![...index.values()].some((list) => list.some(matches)) && <p className="muted">No page matches "{query}".</p>}
    </>
  );
}
