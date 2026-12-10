import { examItems, hasAwsLab, hasLab, labNoun } from '../course';
import { AwsLiveBanner } from './AwsLabSetup';
import { Link } from 'react-router-dom';
import { EXAM, EXAM_DOMAINS } from '../content/curriculum';
import { cards, exams, lessons, questions, tasks } from '../content';
import { Bar, DomainTag, PageHeader, formatDate } from '../components/ui';
import { domainReadiness, overallReadiness, questionStatus, taskStatus } from '../lib/scoring';
import { isDue } from '../lib/srs';
import { buildPlan } from '../lib/plan';
import { todayISO, useProgress } from '../lib/store';
import { PlanItemRow } from './PlanPage';

export function Dashboard() {
  const p = useProgress();
  const today = todayISO();
  const overall = overallReadiness(p);
  const domains = EXAM_DOMAINS.map((d) => ({ d, r: domainReadiness(p, d.id) }));
  const due = cards.filter((c) => isDue(p.cards[c.id])).length;
  const plan = p.settings.examDate ? buildPlan(p.settings.startDate, p.settings.examDate) : [];
  const todayPlan = plan.find((d) => d.date === today);

  // Next tasks: open tasks from the domain where the most exam points are still missing.
  const gap = [...domains].sort((a, b) => b.d.weight * (1 - b.r.readiness) - a.d.weight * (1 - a.r.readiness));
  // AWS lab tasks are optional and cost money, so they are not pushed here.
  const nextTasks = (hasAwsLab ? [] : gap)
    .flatMap(({ d }) => tasks.filter((t) => t.domain === d.id && taskStatus(p.tasks[t.id]) !== 'passed'))
    .slice(0, 5);

  // Next questions: the topics with open questions, from the same domains.
  const nextTopics = gap
    .flatMap(({ d }) =>
      d.competencies.map((c) => ({
        c,
        d,
        open: questions.filter((q) => q.competency === c.id && questionStatus(p.questions[q.id]) !== 'passed').length,
      })),
    )
    .filter((x) => x.open > 0)
    .slice(0, Math.max(0, 5 - nextTasks.length));

  const foundationsLeft = lessons.filter((l) => l.domain === 'foundations' && !p.lessons[l.id]);
  const lastExam = exams
    .flatMap((e) => (p.exams[e.id] ?? []).map((a) => ({ e, a })))
    .sort((x, y) => y.a.at.localeCompare(x.a.at))[0];

  return (
    <>
      <PageHeader
        title="Dashboard"
        sub={`The exam: ${EXAM.tasksRange} ${examItems}, ${EXAM.minutes} minutes, ${EXAM.passMark}% to pass.`}
      />

      {hasAwsLab && <AwsLiveBanner />}

      {!p.settings.examDate && (
        <div className="notice">
          <strong>Set your exam date</strong> to get a day-by-day study plan. <Link to="/settings">Open settings</Link>
        </div>
      )}

      <div className="grid-2">
        <section className="card">
          <h2>Readiness</h2>
          <div className="big-number">
            {Math.round(overall * 100)}
            <span>%</span>
          </div>
          <Bar value={overall} tone={overall >= 0.8 ? 'good' : overall >= 0.5 ? 'warn' : undefined} />
          <p className="muted small">
            Share of practice passed, weighted like the exam. It measures{' '}
            {hasLab ? `what you have proven on your ${labNoun}` : 'the practice questions you answered right at the last try'}, not
            a predicted score. Aim for 80% or more before exam day.
          </p>
          {lastExam && (
            <p>
              Last mock exam: <strong>{Math.round(lastExam.a.score)}%</strong> on {lastExam.e.title} (
              {lastExam.a.score >= EXAM.passMark ? 'pass' : 'below the pass mark'})
            </p>
          )}
        </section>

        <section className="card">
          <h2>By domain</h2>
          <table className="plain">
            <tbody>
              {domains.map(({ d, r }) => (
                <tr key={d.id}>
                  <td>
                    <Link to={!hasAwsLab && (r.tasksTotal > 0 || !r.questionsTotal) ? `/tasks?domain=${d.id}` : `/questions?topic=${d.id}`}>{d.short}</Link>
                    <div className="muted small">
                      {d.weight}% of exam
                      {!hasAwsLab && (r.tasksTotal > 0 || !r.questionsTotal) && ` · ${r.tasksPassed}/${r.tasksTotal} tasks`}
                      {r.questionsTotal > 0 && ` · ${r.questionsRight}/${r.questionsTotal} questions`} · {r.lessonsDone}/
                      {r.lessonsTotal} lessons
                    </div>
                  </td>
                  <td className="bar-cell">
                    <Bar value={r.readiness} />
                  </td>
                  <td className="num">{Math.round(r.readiness * 100)}%</td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>
      </div>

      <div className="grid-2">
        <section className="card">
          <h2>Today{todayPlan ? `: ${todayPlan.title}` : ''}</h2>
          {todayPlan ? (
            <>
              <p className="muted small">{formatDate(todayPlan.date)}</p>
              <ul className="rows">
                {todayPlan.items.map((item) => (
                  <PlanItemRow key={item.id} item={item} />
                ))}
              </ul>
            </>
          ) : (
            <p className="muted">
              {p.settings.examDate
                ? 'Nothing scheduled for today.'
                : hasLab
                  ? 'No plan yet. Start with the lab setup and the first lessons.'
                  : 'No plan yet. Start with the first lessons.'}{' '}
              <Link to="/plan">Open the study plan</Link>
            </p>
          )}
        </section>

        <section className="card">
          <h2>Do next</h2>
          <ul className="rows">
            {foundationsLeft.slice(0, 2).map((l) => (
              <li key={l.id}>
                <Link to={`/learn/${l.id}`}>Lesson: {l.title}</Link>
                <DomainTag id="foundations" />
              </li>
            ))}
            {due > 0 && (
              <li>
                <Link to="/cards">Review {due} speed cards</Link>
              </li>
            )}
            {nextTasks.map((t) => (
              <li key={t.id}>
                <Link to={`/tasks/${t.id}`}>{t.title}</Link>
                <DomainTag id={t.domain} />
              </li>
            ))}
            {nextTopics.map(({ c, d, open }) => (
              <li key={c.id}>
                <Link to={`/questions?topic=${c.id}`}>
                  {open} question{open === 1 ? '' : 's'}: {c.title}
                </Link>
                <DomainTag id={d.id} />
              </li>
            ))}
            {nextTasks.length === 0 && nextTopics.length === 0 && due === 0 && foundationsLeft.length === 0 && (
              <li className="muted">Everything is passed. Sit a mock exam.</li>
            )}
          </ul>
        </section>
      </div>
    </>
  );
}
