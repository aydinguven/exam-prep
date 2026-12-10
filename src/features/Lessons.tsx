import { hasAwsLab, hasLab, labNoun } from '../course';
import { Link, useParams } from 'react-router-dom';
import { DOMAINS, domainById } from '../content/curriculum';
import { lessonById, lessons, questions, tasks } from '../content';
import { Markdown } from '../components/Markdown';
import { DomainTag, PageHeader, StatusDot } from '../components/ui';
import { questionStatus, taskStatus } from '../lib/scoring';
import { update, useProgress } from '../lib/store';

export function LessonList() {
  const p = useProgress();
  return (
    <>
      <PageHeader title="Lessons" sub={hasLab ? `One per exam competency. Read, try the commands on your ${labNoun}, then do the tasks.` : hasAwsLab ? 'One per topic of the exam. Read, answer the questions of the topic, and if you like, build it in AWS with the optional lab tasks.' : 'One per topic of the exam. Read, then answer the questions of the topic.'} />
      {DOMAINS.map((d) => {
        const ls = lessons.filter((l) => l.domain === d.id);
        if (!ls.length) return null;
        return (
          <section className="card" key={d.id}>
            <h2>
              {d.title} {d.weight > 0 && <span className="muted">· {d.weight}%</span>}
            </h2>
            <ul className="rows">
              {ls.map((l) => (
                <li key={l.id} className={p.lessons[l.id] ? 'done' : ''}>
                  <StatusDot status={p.lessons[l.id] ? 'done' : 'new'} />
                  <Link to={`/learn/${l.id}`}>{l.title}</Link>
                  <span className="muted small">{l.minutes} min</span>
                </li>
              ))}
            </ul>
          </section>
        );
      })}
    </>
  );
}

export function LessonPage() {
  const { id = '' } = useParams();
  const p = useProgress();
  const lesson = lessonById(id);
  if (!lesson) return <p>Lesson not found.</p>;
  const related = tasks.filter((t) => t.competency === lesson.competency);
  const relatedQuestions = questions.filter((q) => q.competency === lesson.competency);
  const siblings = lessons.filter((l) => l.domain === lesson.domain);
  const next = siblings[siblings.indexOf(lesson) + 1];
  const done = Boolean(p.lessons[lesson.id]);
  return (
    <>
      <PageHeader
        title={lesson.title}
        sub={
          <>
            <DomainTag id={lesson.domain} /> {domainById(lesson.domain).weight > 0 && `${domainById(lesson.domain).weight}% of the exam · `}
            {lesson.minutes} min read
          </>
        }
      />
      <article className="card prose">
        <Markdown>{lesson.body}</Markdown>
      </article>
      <section className="card">
        <div className="row-between">
          <label className="check">
            <input
              type="checkbox"
              checked={done}
              onChange={(e) =>
                update((d) => {
                  if (e.target.checked) d.lessons[lesson.id] = new Date().toISOString();
                  else delete d.lessons[lesson.id];
                })
              }
            />
            {hasLab ? 'I have read this and tried the commands' : 'I have read this'}
          </label>
          {next && <Link to={`/learn/${next.id}`}>Next lesson: {next.title}</Link>}
        </div>
        {relatedQuestions.length > 0 && (
          <p>
            <Link className="button" to={`/questions?topic=${lesson.competency}`}>
              Practise the {relatedQuestions.length} questions of this topic
            </Link>{' '}
            <span className="muted small">
              {relatedQuestions.filter((q) => questionStatus(p.questions[q.id]) === 'passed').length} right at the last try
            </span>
          </p>
        )}
        {related.length > 0 && (
          <>
            <h2>Tasks for this topic</h2>
            <ul className="rows">
              {related.map((t) => (
                <li key={t.id}>
                  <StatusDot status={taskStatus(p.tasks[t.id])} />
                  <Link to={`/tasks/${t.id}`}>{t.title}</Link>
                  <span className="muted small">{t.minutes} min</span>
                </li>
              ))}
            </ul>
          </>
        )}
      </section>
    </>
  );
}
