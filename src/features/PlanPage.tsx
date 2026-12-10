import { Link } from 'react-router-dom';
import { course } from '../course';
import { PageHeader, StatusDot, formatDate } from '../components/ui';
import { buildPlan, TEMPLATE_DAYS, type PlanItem } from '../lib/plan';
import { questions } from '../content';
import { questionStatus, taskStatus } from '../lib/scoring';
import { todayISO, update, useProgress, type Progress } from '../lib/store';

/** How many of a competency's practice questions have an answer, and how many there are. */
function questionsAnswered(p: Progress, competency: string) {
  const qs = questions.filter((q) => q.competency === competency);
  return { answered: qs.filter((q) => questionStatus(p.questions[q.id]) !== 'new').length, total: qs.length };
}

function itemDone(p: Progress, item: PlanItem): boolean {
  switch (item.type) {
    case 'questions': {
      // Done when every question has been tried once. Getting them right is what readiness measures.
      const { answered, total } = questionsAnswered(p, item.competency);
      return total > 0 && answered === total;
    }
    case 'lesson':
      return Boolean(p.lessons[item.id]);
    case 'task':
      return taskStatus(p.tasks[item.id]) === 'passed';
    case 'exam':
      return (p.exams[item.id]?.length ?? 0) > 0;
    default:
      return Boolean(p.ticks[item.id]);
  }
}

export function PlanItemRow({ item }: { item: PlanItem }) {
  const p = useProgress();
  const done = itemDone(p, item);
  const href =
    item.type === 'lesson'
      ? `/learn/${item.id}`
      : item.type === 'task'
        ? `/tasks/${item.id}`
        : item.type === 'questions'
          ? `/questions?topic=${item.competency}`
        : item.type === 'exam'
          ? `/exams/${item.id}`
          : item.type === 'guide'
            ? `/guide/${item.id}`
            : item.type === 'cards'
              ? '/cards'
              : null;
  const manual = item.type === 'guide' || item.type === 'cards' || item.type === 'review';
  const partial =
    !done &&
    ((item.type === 'task' && taskStatus(p.tasks[item.id]) === 'partial') ||
      (item.type === 'questions' && questionsAnswered(p, item.competency).answered > 0));
  return (
    <li className={done ? 'done' : ''}>
      {manual ? (
        <input
          type="checkbox"
          checked={done}
          aria-label={`Mark done: ${item.label}`}
          onChange={(e) => update((d) => void (d.ticks[item.id] = e.target.checked))}
        />
      ) : (
        <StatusDot status={done ? 'done' : partial ? 'partial' : 'new'} />
      )}
      {href ? <Link to={href}>{item.label}</Link> : <span>{item.label}</span>}
    </li>
  );
}

export function PlanPage() {
  const p = useProgress();
  const today = todayISO();
  if (!p.settings.examDate) {
    return (
      <>
        <PageHeader title="Study plan" />
        <div className="notice">
          Set your exam date in <Link to="/settings">Settings</Link> and the plan is laid out day by day up to it.
        </div>
      </>
    );
  }
  const plan = buildPlan(p.settings.startDate, p.settings.examDate);
  return (
    <>
      <PageHeader
        title="Study plan"
        sub={`${plan.length} days, from ${formatDate(p.settings.startDate)} to ${formatDate(p.settings.examDate)}. ${course.plan.note}`}
      />
      {plan.length < 21 && (
        <div className="notice">
          This is a tight schedule: {plan.length} days for about {TEMPLATE_DAYS} days of material. Days are merged, so expect
          longer sessions, or move the exam date in <Link to="/settings">Settings</Link>.
        </div>
      )}
      {plan.map((day) => {
        const done = day.items.filter((i) => itemDone(p, i)).length;
        const isToday = day.date === today;
        return (
          <details key={day.index} className={`card plan-day ${isToday ? 'today' : ''}`} open={isToday}>
            <summary>
              <span className="plan-date">
                Day {day.index + 1} · {formatDate(day.date)}
                {isToday && <span className="badge">today</span>}
              </span>
              <span className="plan-title">{day.title}</span>
              <span className="muted small">
                {done}/{day.items.length}
              </span>
            </summary>
            <ul className="rows">
              {day.items.map((item) => (
                <PlanItemRow key={item.id} item={item} />
              ))}
            </ul>
          </details>
        );
      })}
    </>
  );
}
