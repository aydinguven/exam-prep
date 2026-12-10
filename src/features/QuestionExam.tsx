import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { examItems } from '../course';
import { EXAM, domainById } from '../content/curriculum';
import type { Exam } from '../content/types';
import { Bar, DomainTag, PageHeader, formatClock } from '../components/ui';
import { correctCount, gradeAnswers, scoreExam } from '../lib/scoring';
import { update, useProgress, type ExamAttempt } from '../lib/store';
import { QuestionCard } from './Questions';

/** A mock exam made of questions: answered in the app against the clock, scored when it is handed in. */
export function QuestionExam({ exam }: { exam: Exam }) {
  const p = useProgress();
  const run = p.examRun?.examId === exam.id ? p.examRun : null;
  const otherRun = p.examRun && p.examRun.examId !== exam.id ? p.examRun : null;
  const attempts = p.exams[exam.id] ?? [];
  const [reviewing, setReviewing] = useState<ExamAttempt | null>(null);
  const [finishing, setFinishing] = useState(false);

  if (run && !finishing) return <RunView exam={exam} onFinish={() => setFinishing(true)} />;
  if (run && finishing) {
    return (
      <FinishView
        exam={exam}
        onBack={() => setFinishing(false)}
        onScored={(a) => {
          setFinishing(false);
          setReviewing(a);
        }}
      />
    );
  }
  if (reviewing) return <ReviewView exam={exam} attempt={reviewing} onClose={() => setReviewing(null)} />;

  const multi = exam.questions.filter((q) => correctCount(q) > 1).length;
  return (
    <>
      <PageHeader title={exam.title} sub={`${exam.questions.length} questions · ${exam.minutes} minutes · ${EXAM.passMark}% to pass`} />
      <section className="card">
        <h2>Before you start</h2>
        <ol>
          <li>
            Set aside {exam.minutes} minutes in one piece. That is {Math.round((exam.minutes * 60) / exam.questions.length)} seconds
            a question on average.
          </li>
          <li>Close the lessons, your notes and every other tab. The exam gives you no documentation.</li>
          <li>
            {multi} of the {exam.questions.length} questions ask for more than one answer and say how many. They are right only
            when every answer is right.
          </li>
          <li>An unanswered question is a wrong one, so never leave one empty: guess, flag it, and come back.</li>
          <li>Start. The clock keeps running if you close the page, and your answers are kept.</li>
        </ol>
        {otherRun ? (
          <p className="error">
            Another mock exam is in progress. <Link to={`/exams/${otherRun.examId}`}>Go to it</Link>
          </p>
        ) : (
          <button
            type="button"
            className="primary"
            onClick={() => update((d) => void (d.examRun = { examId: exam.id, startedAt: Date.now(), flagged: [], done: [], answers: {} }))}
          >
            Start the {exam.minutes}-minute clock
          </button>
        )}
        {attempts.length > 0 && (
          <p className="muted small">
            You have sat this exam before. A second sitting measures your memory of these questions more than your knowledge.
          </p>
        )}
      </section>
      {attempts.length > 0 && (
        <section className="card">
          <h2>Past attempts</h2>
          <ul className="rows">
            {[...attempts].reverse().map((a) => (
              <li key={a.at}>
                <button type="button" className="link" onClick={() => setReviewing(a)}>
                  {new Date(a.at).toLocaleString()}
                </button>
                <strong>{Math.round(a.score)}%</strong>
                <span className={a.score >= EXAM.passMark ? 'good' : 'bad'}>{a.score >= EXAM.passMark ? 'Pass' : 'Below pass mark'}</span>
                <span className="muted small">{formatClock(a.seconds)}</span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

function useClock() {
  const [now, setNow] = useState(Date.now());
  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, []);
  return now;
}

function RunView({ exam, onFinish }: { exam: Exam; onFinish: () => void }) {
  const p = useProgress();
  const run = p.examRun!;
  const answers = run.answers ?? {};
  const [index, setIndex] = useState(() => {
    // Coming back to a running exam: continue at the first question without an answer.
    const open = exam.questions.findIndex((q) => !(run.answers?.[q.id]?.length));
    return open < 0 ? 0 : open;
  });
  const now = useClock();
  const remaining = exam.minutes * 60 - (now - run.startedAt) / 1000;
  const q = exam.questions[index];
  const answered = exam.questions.filter((x) => answers[x.id]?.length).length;
  const flagged = run.flagged.includes(q.id);
  const go = (i: number) => {
    setIndex(Math.max(0, Math.min(exam.questions.length - 1, i)));
    window.scrollTo(0, 0);
  };

  return (
    <>
      <PageHeader
        title={exam.title}
        sub={`Question ${index + 1} of ${exam.questions.length} · ${answered} answered`}
        actions={
          <>
            <div className={`timer ${remaining < 600 ? 'over' : ''}`}>{remaining > 0 ? formatClock(remaining) : `+${formatClock(-remaining)}`}</div>
            <button type="button" className="primary" onClick={onFinish}>
              Finish exam
            </button>
          </>
        }
      />
      {remaining <= 0 && (
        <div className="notice warn">Time is up. The real exam would have ended here; finish and score what you have.</div>
      )}
      <div className="exam-nav" role="tablist" aria-label="Exam questions">
        {exam.questions.map((x, i) => (
          <button
            key={x.id}
            type="button"
            role="tab"
            aria-selected={i === index}
            aria-label={`Question ${i + 1}${answers[x.id]?.length ? ', answered' : ''}${run.flagged.includes(x.id) ? ', flagged' : ''}`}
            className={[i === index ? 'current' : '', answers[x.id]?.length ? 'done' : '', run.flagged.includes(x.id) ? 'flagged' : ''].join(' ')}
            onClick={() => go(i)}
          >
            {i + 1}
          </button>
        ))}
      </div>
      <QuestionCard
        key={q.id}
        question={q}
        picked={answers[q.id] ?? []}
        heading={`Question ${index + 1}`}
        onPick={(picked) =>
          update((d) => {
            const a = (d.examRun!.answers ??= {});
            if (picked.length) a[q.id] = picked;
            else delete a[q.id];
          })
        }
      />
      <div className="actions">
        <button
          type="button"
          onClick={() =>
            update((d) => {
              const list = d.examRun!.flagged;
              const at = list.indexOf(q.id);
              if (at >= 0) list.splice(at, 1);
              else list.push(q.id);
            })
          }
        >
          {flagged ? 'Remove flag' : 'Flag to revisit'}
        </button>
        <span className="spacer" />
        <button type="button" disabled={index === 0} onClick={() => go(index - 1)}>
          Previous
        </button>
        {index === exam.questions.length - 1 ? (
          <button type="button" className="primary" onClick={onFinish}>
            Finish exam
          </button>
        ) : (
          <button type="button" className="primary" onClick={() => go(index + 1)}>
            Next
          </button>
        )}
      </div>
    </>
  );
}

function FinishView({ exam, onBack, onScored }: { exam: Exam; onBack: () => void; onScored: (a: ExamAttempt) => void }) {
  const p = useProgress();
  const run = p.examRun!;
  const answers = run.answers ?? {};
  const [frozen] = useState(() => Math.round((Date.now() - run.startedAt) / 1000));
  const number = (id: string) => exam.questions.findIndex((q) => q.id === id) + 1;
  const open = exam.questions.filter((q) => (answers[q.id]?.length ?? 0) < correctCount(q)).map((q) => number(q.id));
  const flagged = run.flagged.map(number).filter((n) => n > 0).sort((a, b) => a - b);

  const submit = () => {
    const results = gradeAnswers(exam, answers);
    const attempt: ExamAttempt = {
      at: new Date().toISOString(),
      seconds: frozen,
      results,
      answers,
      score: scoreExam(exam, results).score,
    };
    update((d) => {
      (d.exams[exam.id] ??= []).push(attempt);
      d.examRun = null;
    });
    onScored(attempt);
  };

  return (
    <>
      <PageHeader title={`Finish ${exam.title}`} sub={`Time used: ${formatClock(frozen)}`} />
      <section className="card">
        {open.length > 0 ? (
          <p className="error">
            {open.length} question{open.length === 1 ? ' is' : 's are'} not fully answered and will count as wrong: {open.join(', ')}.
          </p>
        ) : (
          <p>Every question has an answer.</p>
        )}
        {flagged.length > 0 && <p>Flagged to revisit: {flagged.join(', ')}.</p>}
        <p className="muted">Once you hand in, the answers are shown and this sitting is over.</p>
        <div className="actions">
          <button type="button" className="primary" onClick={submit}>
            Hand in and score
          </button>
          <button type="button" onClick={onBack}>
            Back to the questions
          </button>
          <span className="spacer" />
          <button
            type="button"
            className="danger"
            onClick={() => {
              if (confirm('Abandon this exam without a score?')) update((d) => void (d.examRun = null));
            }}
          >
            Abandon exam
          </button>
        </div>
      </section>
    </>
  );
}

function ReviewView({ exam, attempt, onClose }: { exam: Exam; attempt: ExamAttempt; onClose: () => void }) {
  const s = scoreExam(exam, attempt.results);
  const pass = s.score >= EXAM.passMark;
  const right = exam.questions.filter((q) => attempt.results[q.id] === '1').length;
  const [onlyWrong, setOnlyWrong] = useState(true);
  const shown = exam.questions.map((q, i) => ({ q, i })).filter(({ q }) => !onlyWrong || attempt.results[q.id] !== '1');
  return (
    <>
      <PageHeader
        title={`${exam.title}: ${Math.round(s.score)}%`}
        sub={`${right} of ${exam.questions.length} right · ${pass ? 'Pass' : 'Below the pass mark'} (${EXAM.passMark}% needed) · ${formatClock(attempt.seconds)} used`}
        actions={
          <button type="button" onClick={onClose}>
            Close
          </button>
        }
      />
      <section className="card">
        <h2>By domain</h2>
        <table className="plain">
          <tbody>
            {s.byDomain
              .filter((d) => d.possible > 0)
              .map((d) => (
                <tr key={d.id}>
                  <td>{domainById(d.id).short}</td>
                  <td className="bar-cell">
                    <Bar value={d.earned / d.possible} tone={(d.earned / d.possible) * 100 >= EXAM.passMark ? 'good' : 'bad'} />
                  </td>
                  <td className="num">
                    {d.earned} / {d.possible}
                  </td>
                </tr>
              ))}
          </tbody>
        </table>
        <p className="muted small">
          The real exam has {EXAM.tasksRange} {examItems}, reports a scaled score and counts only part of the questions. Read this
          result as a share of right answers, not as a predicted score.
        </p>
        <label className="check">
          <input type="checkbox" checked={onlyWrong} onChange={(e) => setOnlyWrong(e.target.checked)} />
          Show only the questions I got wrong ({exam.questions.length - right})
        </label>
      </section>
      {shown.length === 0 && <p className="muted">Nothing to show: every answer was right.</p>}
      {shown.map(({ q, i }) => (
        <QuestionCard
          key={q.id}
          question={q}
          picked={attempt.answers?.[q.id] ?? []}
          revealed
          heading={`Question ${i + 1}: ${attempt.results[q.id] === '1' ? 'right' : (attempt.answers?.[q.id]?.length ?? 0) ? 'wrong' : 'not answered'}`}
          aside={
            <>
              <DomainTag id={q.domain} /> ·{' '}
            </>
          }
        />
      ))}
    </>
  );
}
