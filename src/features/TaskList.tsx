import { hasAwsLab, hasCluster } from '../course';
import { AwsLiveBanner } from './AwsLabSetup';
import { Link, useSearchParams } from 'react-router-dom';
import { DOMAINS, competencyTitle } from '../content/curriculum';
import { tasks } from '../content';
import { Difficulty, PageHeader, StatusDot } from '../components/ui';
import { taskStatus } from '../lib/scoring';
import { useProgress } from '../lib/store';

export function TaskList() {
  const p = useProgress();
  const [params, setParams] = useSearchParams();
  const domain = params.get('domain') ?? 'all';
  const status = params.get('status') ?? 'all';
  const kind = params.get('kind') ?? 'all';

  const set = (key: string, value: string) => {
    const next = new URLSearchParams(params);
    if (value === 'all') next.delete(key);
    else next.set(key, value);
    setParams(next, { replace: true });
  };

  const shown = tasks.filter(
    (t) =>
      (domain === 'all' || t.domain === domain) &&
      (kind === 'all' || t.kind === kind) &&
      (status === 'all' || taskStatus(p.tasks[t.id]) === status),
  );
  const passed = tasks.filter((t) => taskStatus(p.tasks[t.id]) === 'passed').length;

  return (
    <>
      <PageHeader
        title="Tasks"
        sub={
          hasAwsLab
            ? `${passed} of ${tasks.length} passed. Optional: each task builds real resources in your own AWS account, which can cost money. Set up, solve, check, then reset.`
            : `${passed} of ${tasks.length} passed. Each task runs on your lab ${hasCluster ? 'cluster' : 'machines'}: set up, solve against the clock, check.`
        }
      />
      {hasAwsLab && <AwsLiveBanner />}
      <div className="filters">
        <label>
          Domain
          <select value={domain} onChange={(e) => set('domain', e.target.value)}>
            <option value="all">All</option>
            {DOMAINS.filter((d) => tasks.some((t) => t.domain === d.id)).map((d) => (
              <option key={d.id} value={d.id}>
                {d.short}
                {d.weight ? ` (${d.weight}%)` : ''}
              </option>
            ))}
          </select>
        </label>
        <label>
          Type
          <select value={kind} onChange={(e) => set('kind', e.target.value)}>
            <option value="all">All</option>
            <option value="build">Build</option>
            <option value="troubleshoot">Troubleshoot</option>
          </select>
        </label>
        <label>
          Status
          <select value={status} onChange={(e) => set('status', e.target.value)}>
            <option value="all">All</option>
            <option value="new">Not started</option>
            <option value="partial">Attempted</option>
            <option value="passed">Passed</option>
          </select>
        </label>
      </div>

      {DOMAINS.map((d) => {
        const mine = shown.filter((t) => t.domain === d.id);
        if (!mine.length) return null;
        return (
          <section className="card" key={d.id}>
            <h2>
              {d.title} {d.weight > 0 && <span className="muted">· {d.weight}%</span>}
            </h2>
            <div className="table-wrap">
              <table className="list">
                <tbody>
                  {mine.map((t) => (
                    <tr key={t.id}>
                      <td className="narrow">
                        <StatusDot status={taskStatus(p.tasks[t.id])} />
                      </td>
                      <td>
                        <Link to={`/tasks/${t.id}`}>{t.title}</Link>
                        <div className="muted small">{competencyTitle(t.competency)}</div>
                      </td>
                      <td className="muted small nowrap">{t.kind === 'troubleshoot' ? 'Troubleshoot' : 'Build'}</td>
                      <td className="small nowrap">
                        <Difficulty level={t.difficulty} />
                      </td>
                      <td className="muted small nowrap num">{t.minutes} min</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
        );
      })}
      {shown.length === 0 && <p className="muted">No tasks match these filters.</p>}
    </>
  );
}
