import { OpenTerminalButton } from './TerminalDock';
import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { cmd, course, examItems, hasLab, labNoun, resultTag } from '../course';
import { EXAM, domainById } from '../content/curriculum';
import { examById, exams, examSize, taskById } from '../content';
import type { Exam } from '../content/types';
import { Command, Markdown } from '../components/Markdown';
import { LabLog, useLabRunner } from '../components/LabRunner';
import { LabPowerNote, SnapshotHint } from '../components/LabPower';
import { Bar, DomainTag, PageHeader, formatClock } from '../components/ui';
import { useLabBridge } from '../lib/labClient';
import { parseResultCode } from '../lib/resultCode';
import { scoreExam } from '../lib/scoring';
import { update, useProgress, type ExamAttempt } from '../lib/store';
import { CheckResults } from './TaskPage';
import { QuestionExam } from './QuestionExam';
import { examDetailsFor, parseCheckDetails, rememberExamDetails } from '../lib/checkDetails';

const letter = (examId: string) => examId.replace('exam-', '');

export function ExamList() {
  const p = useProgress();
  return (
    <>
      <PageHeader
        title="Mock exams"
        sub={
          exams.some((e) => e.questions.length)
            ? `${EXAM.minutes} minutes and ${EXAM.tasksRange} ${examItems}, spread over the domains like the real exam, ${EXAM.passMark}% to pass. No answers until you hand in.`
            : `${EXAM.minutes} minutes, tasks weighted like the real exam, ${EXAM.passMark}% to pass. No hints, no solutions until you finish.`
        }
      />
      {exams.length === 0 && <p className="muted">No mock exams are installed.</p>}
      {exams.map((e) => {
        const attempts = p.exams[e.id] ?? [];
        const best = attempts.length ? Math.max(...attempts.map((a) => a.score)) : null;
        const running = p.examRun?.examId === e.id;
        return (
          <section className="card" key={e.id}>
            <div className="row-between">
              <div>
                <h2>{e.title}</h2>
                <p className="muted">
                  {examSize(e)} {e.questions.length ? 'questions' : 'tasks'} · {e.minutes} minutes
                  {best !== null && (
                    <>
                      {' '}
                      · best score <strong>{Math.round(best)}%</strong> over {attempts.length} attempt
                      {attempts.length > 1 ? 's' : ''}
                    </>
                  )}
                </p>
              </div>
              <Link className="button primary" to={`/exams/${e.id}`}>
                {running ? 'Continue' : attempts.length ? 'Open' : 'Start'}
              </Link>
            </div>
          </section>
        );
      })}
      <section className="card">
        <h2>Make it count</h2>
        <ul>
          <li>Sit each exam once, in one go, when the study plan says so. A second sitting tells you much less.</li>
          <li>
            {!hasLab
              ? 'The exam gives you no documentation and no notes. Close everything else.'
              : course.docs.offline
                ? 'The exam has no internet. Use only the man pages and the documentation installed on the machines.'
                : 'Use only the documentation sites allowed in the exam, in one extra browser tab.'}
          </li>
          <li>
            {hasLab
              ? 'Skip anything that stalls for more than a few minutes, flag it, and come back.'
              : 'When a question stalls for more than two minutes, choose your best guess, flag it, and come back.'}
          </li>
        </ul>
      </section>
    </>
  );
}

export function ExamPage() {
  const { id = '' } = useParams();
  const exam = examById(id);
  if (!exam) return <p>Exam not found.</p>;
  return exam.questions.length ? <QuestionExam key={exam.id} exam={exam} /> : <ExamView key={exam.id} exam={exam} />;
}

function ExamView({ exam }: { exam: Exam }) {
  const p = useProgress();
  const run = p.examRun?.examId === exam.id ? p.examRun : null;
  const otherRun = p.examRun && p.examRun.examId !== exam.id ? p.examRun : null;
  const attempts = p.exams[exam.id] ?? [];
  const [reviewing, setReviewing] = useState<ExamAttempt | null>(null);
  const [finishing, setFinishing] = useState(false);
  const bridge = useLabBridge();
  const runner = useLabRunner(bridge.host);

  if (run && !finishing) return <ExamRunView exam={exam} onFinish={() => setFinishing(true)} />;
  if (run && finishing) return <ExamFinish exam={exam} onBack={() => setFinishing(false)} onScored={(a) => { setFinishing(false); setReviewing(a); }} />;
  if (reviewing) return <ExamReview exam={exam} attempt={reviewing} onClose={() => setReviewing(null)} />;

  return (
    <>
      <PageHeader title={exam.title} sub={`${exam.tasks.length} tasks · ${exam.minutes} minutes · ${EXAM.passMark}% to pass`} />
      <section className="card">
        <h2>Before you start</h2>
        <ol>
          <li>
            Take a snapshot of the lab: <SnapshotHint name={`before-${exam.id}`} />.
          </li>
          <li>
            Prepare all tasks on <code>cp1</code> (takes a few minutes):
            <Command>{`sudo ${cmd} setup-exam ${letter(exam.id)}`}</Command>
            <LabPowerNote what="the exam" />
            <div className="actions lab-bar">
              <OpenTerminalButton />
            </div>
            {bridge.configured && (
              <>
                <div className="actions lab-bar">
                  <button type="button" disabled={runner.busy} onClick={() => runner.run('doctor')}>
                    {runner.activeAction === 'doctor' ? 'Checking...' : `Check ${labNoun} (${cmd} doctor)`}
                  </button>
                  <button
                    type="button"
                    disabled={runner.busy}
                    onClick={() => runner.run('setup-exam', { id: letter(exam.id) })}
                  >
                    {runner.activeAction === 'setup-exam' ? 'Setting up exam...' : 'Run setup-exam on cp1'}
                  </button>
                </div>
                <LabLog output={runner.output} status={runner.status} onClear={runner.clear} />
              </>
            )}
          </li>
          <li>Close everything except this page, your terminal and one tab for the allowed docs.</li>
          <li>Start. The clock keeps running if you close the page.</li>
        </ol>
        {otherRun ? (
          <p className="error">
            Another mock exam is in progress. <Link to={`/exams/${otherRun.examId}`}>Go to it</Link>
          </p>
        ) : (
          <button
            type="button"
            className="primary"
            onClick={() => update((d) => void (d.examRun = { examId: exam.id, startedAt: Date.now(), flagged: [], done: [] }))}
          >
            Start the {exam.minutes}-minute clock
          </button>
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
                <span className={a.score >= EXAM.passMark ? 'good' : 'bad'}>
                  {a.score >= EXAM.passMark ? 'Pass' : 'Below pass mark'}
                </span>
                <span className="muted small">{formatClock(a.seconds)}</span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

function ExamRunView({ exam, onFinish }: { exam: Exam; onFinish: () => void }) {
  const p = useProgress();
  const run = p.examRun!;
  const [index, setIndex] = useState(0);
  const [now, setNow] = useState(Date.now());

  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, []);

  const remaining = exam.minutes * 60 - (now - run.startedAt) / 1000;
  const entry = exam.tasks[index];
  const task = taskById(entry.id);
  const toggle = (key: 'flagged' | 'done') =>
    update((d) => {
      const list = d.examRun![key];
      const at = list.indexOf(entry.id);
      if (at >= 0) list.splice(at, 1);
      else list.push(entry.id);
    });

  return (
    <>
      <PageHeader
        title={exam.title}
        sub={`Task ${index + 1} of ${exam.tasks.length}`}
        actions={
          <>
            <div className={`timer ${remaining < 600 ? 'over' : ''}`}>
              {remaining > 0 ? formatClock(remaining) : `+${formatClock(-remaining)}`}
            </div>
            <button type="button" className="primary" onClick={onFinish}>
              Finish exam
            </button>
          </>
        }
      />
      {remaining <= 0 && (
        <div className="notice warn">Time is up. In the real exam the session would have ended; finish and score what you have.</div>
      )}
      <div className="exam-nav" role="tablist" aria-label="Exam tasks">
        {exam.tasks.map((t, i) => (
          <button
            key={t.id}
            type="button"
            role="tab"
            aria-selected={i === index}
            className={[
              i === index ? 'current' : '',
              run.done.includes(t.id) ? 'done' : '',
              run.flagged.includes(t.id) ? 'flagged' : '',
            ].join(' ')}
            onClick={() => setIndex(i)}
          >
            {i + 1}
          </button>
        ))}
      </div>
      {task ? (
        <section className="card task-prompt">
          <div className="row-between">
            <h2>
              Task {index + 1} <span className="muted">· {entry.points}%</span>
            </h2>
            <span className="host">
              Solve this task on host <code>{task.host}</code>
            </span>
          </div>
          <Markdown>{task.prompt}</Markdown>
          <div className="actions">
            <button type="button" onClick={() => toggle('done')}>
              {run.done.includes(entry.id) ? 'Unmark done' : 'Mark done'}
            </button>
            <button type="button" onClick={() => toggle('flagged')}>
              {run.flagged.includes(entry.id) ? 'Remove flag' : 'Flag to revisit'}
            </button>
            <span className="spacer" />
            <button type="button" disabled={index === 0} onClick={() => setIndex(index - 1)}>
              Previous
            </button>
            <button type="button" disabled={index === exam.tasks.length - 1} onClick={() => setIndex(index + 1)}>
              Next
            </button>
          </div>
        </section>
      ) : (
        <p className="error">Task {entry.id} is missing from lab/tasks.</p>
      )}
    </>
  );
}

function ExamFinish({ exam, onBack, onScored }: { exam: Exam; onBack: () => void; onScored: (a: ExamAttempt) => void }) {
  const p = useProgress();
  const run = p.examRun!;
  const [code, setCode] = useState('');
  const [error, setError] = useState('');
  const [frozen] = useState(() => Math.round((Date.now() - run.startedAt) / 1000));
  const bridge = useLabBridge();
  const runner = useLabRunner(bridge.host);

  const submit = (raw = code) => {
    const parsed = parseResultCode(raw);
    if (!parsed || parsed.kind !== 'exam' || parsed.id !== exam.id) {
      setError(`Paste the line starting with "${resultTag} ${exam.id}" that check-exam printed.`);
      return;
    }
    const missing = exam.tasks.filter((t) => !(t.id in parsed.results));
    if (missing.length) {
      setError(`The result has no entry for ${missing.map((m) => m.id).join(', ')}. Copy the lab folder to cp1 again and re-run the check.`);
      return;
    }
    const wrongLength = exam.tasks
      .map((t) => {
        const expected = taskById(t.id)?.checks.length ?? 0;
        const actual = parsed.results[t.id]?.length ?? 0;
        return expected > 0 && actual !== expected ? `${t.id} (got ${actual}, expected ${expected})` : null;
      })
      .filter(Boolean);
    if (wrongLength.length) {
      setError(`Check count mismatch for ${wrongLength.join(', ')}. Sync the lab folder to cp1 and re-run check-exam.`);
      return;
    }
    const attempt: ExamAttempt = {
      at: new Date().toISOString(),
      seconds: frozen,
      results: parsed.results,
      score: scoreExam(exam, parsed.results).score,
    };
    update((d) => {
      (d.exams[exam.id] ??= []).push(attempt);
      d.examRun = null;
    });
    rememberExamDetails(attempt.at, parseCheckDetails(raw));
    onScored(attempt);
  };

  const runCheckExam = async () => {
    setError('');
    const res = await runner.run('check-exam', { id: letter(exam.id) });
    if (res?.ok) {
      const line = res.stdout.split(/\r?\n/).reverse().find((l) => l.includes(`${resultTag} ${exam.id}`));
      if (line) setCode(line.slice(line.lastIndexOf(`${resultTag} `)).trim());
      submit(res.stdout);
    }
  };

  return (
    <>
      <PageHeader title={`Finish ${exam.title}`} sub={`Time used: ${formatClock(frozen)}`} />
      <section className="card">
        <p>
          Stop working. On <code>cp1</code>, score every task in one go and paste the last line:
        </p>
        <Command>{`sudo ${cmd} check-exam ${letter(exam.id)}`}</Command>
        {bridge.configured && (
          <div className="actions lab-bar">
            <button type="button" className="primary" disabled={runner.busy} onClick={runCheckExam}>
              {runner.activeAction === 'check-exam' ? 'Scoring on cp1...' : 'Run check-exam on cp1'}
            </button>
          </div>
        )}
        <textarea
          rows={3}
          value={code}
          aria-label={`Result line from ${cmd} check-exam`}
          placeholder={`${resultTag} ${exam.id} ...`}
          onChange={(e) => setCode(e.target.value)}
        />
        {error && <p className="error">{error}</p>}
        {bridge.configured && <LabLog output={runner.output} status={runner.status} onClear={runner.clear} />}
        <div className="actions">
          <button type="button" className={bridge.configured ? '' : 'primary'} onClick={() => submit()} disabled={!code.trim()}>
            Score my exam
          </button>
          <button type="button" onClick={onBack}>
            Back to the tasks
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

function ExamReview({ exam, attempt, onClose }: { exam: Exam; attempt: ExamAttempt; onClose: () => void }) {
  const s = scoreExam(exam, attempt.results);
  const pass = s.score >= EXAM.passMark;
  const details = examDetailsFor(attempt.at);
  const bridge = useLabBridge();
  const runner = useLabRunner(bridge.host);
  return (
    <>
      <PageHeader
        title={`${exam.title}: ${Math.round(s.score)}%`}
        sub={`${pass ? 'Pass' : 'Below the pass mark'} (${EXAM.passMark}% needed) · ${formatClock(attempt.seconds)} used`}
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
                    <Bar value={d.earned / d.possible} tone={d.earned / d.possible >= 0.66 ? 'good' : 'bad'} />
                  </td>
                  <td className="num">
                    {d.earned.toFixed(1)} / {d.possible}
                  </td>
                </tr>
              ))}
          </tbody>
        </table>
        <p className="muted small">
          Clean up with <code>
            sudo {cmd} reset-exam {letter(exam.id)}
          </code>, or roll back to your snapshot.
        </p>
        {bridge.configured && (
          <>
            <div className="actions lab-bar">
              <button
                type="button"
                disabled={runner.busy}
                onClick={() => runner.run('reset-exam', { id: letter(exam.id) })}
              >
                {runner.activeAction === 'reset-exam' ? 'Resetting exam...' : 'Run reset-exam on cp1'}
              </button>
            </div>
            <LabLog output={runner.output} status={runner.status} open={runner.status !== 'ok'} onClear={runner.clear} />
          </>
        )}
      </section>
      {exam.tasks.map((entry, i) => {
        const task = taskById(entry.id);
        if (!task) return null;
        const bits = attempt.results[entry.id] ?? '';
        const full = bits.length > 0 && !bits.includes('0');
        return (
          <details className="card" key={entry.id} open={!full}>
            <summary>
              <span className={full ? 'good' : 'bad'}>{full ? 'PASS' : 'LOST POINTS'}</span> Task {i + 1}: {task.title}{' '}
              <DomainTag id={task.domain} /> <span className="muted small">{entry.points}%</span>
            </summary>
            <Markdown>{task.prompt}</Markdown>
            <CheckResults task={task} bits={bits.padEnd(task.checks.length, '0')} details={details[entry.id]} />
            <h3>Solution</h3>
            <Markdown>{task.solution}</Markdown>
          </details>
        );
      })}
    </>
  );
}
