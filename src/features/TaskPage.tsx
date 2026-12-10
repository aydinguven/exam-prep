import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { cmd, course, hasAwsLab, labNoun, resultTag, storagePrefix } from '../course';
import { competencyTitle } from '../content/curriculum';
import { lessons, taskById, tasks } from '../content';
import type { Task } from '../content/types';
import { Command, Markdown } from '../components/Markdown';
import { LabLog, useLabRunner } from '../components/LabRunner';
import { LabPowerNote, SnapshotHint } from '../components/LabPower';
import { OpenTerminalButton } from './TerminalDock';
import { Difficulty, DomainTag, PageHeader, formatClock } from '../components/ui';
import { useLabBridge } from '../lib/labClient';
import { explainCheck, parseCheckDetails, type CheckDetail } from '../lib/checkDetails';
import { parseResultCode } from '../lib/resultCode';
import { bitsRatio } from '../lib/scoring';
import { update, useProgress } from '../lib/store';
import { clearLive, markLive, sinceText } from '../lib/awsLab';

const Value = ({ children }: { children: string }) =>
  children === '' ? <span className="muted">(nothing)</span> : <code className="check-value">{children}</code>;

/** What one failed check found, behind a click: the expected value can give the answer away. */
function CheckWhy({ detail }: { detail: CheckDetail }) {
  const why = explainCheck(detail);
  const compared = why.found !== undefined && why.expected !== undefined;
  return (
    <details className="check-why">
      <summary className="small">What the check found</summary>
      {why.note && <p className="small">{why.note}</p>}
      {compared && (
        <dl>
          <dt>Found</dt>
          <dd>
            <Value>{why.found!}</Value>
          </dd>
          <dt>Expected</dt>
          <dd>
            <Value>{why.expected!}</Value>
          </dd>
        </dl>
      )}
      {why.lastStep && (
        <>
          <p className="small muted">The check stopped at this step (exit code {why.exitCode}):</p>
          <pre className="check-pre">{why.lastStep}</pre>
        </>
      )}
      {why.output ? (
        <>
          <p className="small muted">{compared || why.lastStep ? 'It also printed:' : `The check failed with exit code ${why.exitCode} and printed:`}</p>
          <pre className="check-pre">{why.output}</pre>
        </>
      ) : (
        !compared && !why.lastStep && !why.note && <p className="small muted">The check failed with exit code {why.exitCode} and printed nothing.</p>
      )}
      <details className="check-cmd">
        <summary className="small muted">The check's command</summary>
        <pre className="check-pre">{why.cmd}</pre>
      </details>
    </details>
  );
}

export function CheckResults({ task, bits, details }: { task: Task; bits: string; details?: Record<number, CheckDetail> }) {
  return (
    <ul className="checks">
      {task.checks.map((c, i) => (
        <li key={i} className={bits[i] === '1' ? 'pass' : 'fail'}>
          <span className="verdict">{bits[i] === '1' ? 'PASS' : 'FAIL'}</span> {c}
          {bits[i] !== '1' && details?.[i] && <CheckWhy detail={details[i]} />}
        </li>
      ))}
    </ul>
  );
}

export function TaskPage() {
  const { id = '' } = useParams();
  const task = taskById(id);
  // Remount per task so timers, hints and results never leak between tasks.
  return task ? <TaskView key={task.id} task={task} /> : <p>Task not found.</p>;
}

interface TaskSession {
  startedAt: number | null;
  hints: number;
  solutionSeen: boolean;
}

const sessionKey = (taskId: string) => `${storagePrefix}-session-${taskId}`;
const legacyTimerKey = (taskId: string) => `${storagePrefix}-timer-${taskId}`;

function loadTaskSession(taskId: string): TaskSession {
  try {
    const raw = sessionStorage.getItem(sessionKey(taskId));
    if (raw) {
      const parsed = JSON.parse(raw) as Partial<TaskSession>;
      return {
        startedAt: typeof parsed.startedAt === 'number' ? parsed.startedAt : null,
        hints: typeof parsed.hints === 'number' && parsed.hints >= 0 ? parsed.hints : 0,
        solutionSeen: Boolean(parsed.solutionSeen),
      };
    }
    const legacy = sessionStorage.getItem(legacyTimerKey(taskId));
    if (legacy) {
      const num = Number(legacy);
      return { startedAt: Number.isFinite(num) ? num : null, hints: 0, solutionSeen: false };
    }
  } catch {
    // Ignore blocked or malformed sessionStorage.
  }
  return { startedAt: null, hints: 0, solutionSeen: false };
}

function saveTaskSession(taskId: string, session: TaskSession) {
  try {
    if (session.startedAt === null && session.hints === 0 && !session.solutionSeen) {
      sessionStorage.removeItem(sessionKey(taskId));
      sessionStorage.removeItem(legacyTimerKey(taskId));
      return;
    }
    sessionStorage.setItem(sessionKey(taskId), JSON.stringify(session));
  } catch {
    // Ignore storage quota/access errors.
  }
}

function clearTaskSession(taskId: string) {
  try {
    sessionStorage.removeItem(sessionKey(taskId));
    sessionStorage.removeItem(legacyTimerKey(taskId));
  } catch {
    // Ignore storage access errors.
  }
}

function TaskView({ task }: { task: Task }) {
  const p = useProgress();
  const attempts = p.tasks[task.id] ?? [];
  const [initialSession] = useState<TaskSession>(() => loadTaskSession(task.id));

  const [startedAt, setStartedAt] = useState<number | null>(initialSession.startedAt);
  const [now, setNow] = useState(Date.now());
  const [hints, setHints] = useState(initialSession.hints);
  const [solutionOpen, setSolutionOpen] = useState(false);
  const [solutionSeenBeforeResult, setSolutionSeenBeforeResult] = useState(initialSession.solutionSeen);
  const [code, setCode] = useState('');
  const [error, setError] = useState('');
  const [result, setResult] = useState<string | null>(null);
  const [details, setDetails] = useState<Record<number, CheckDetail>>({});
  const [manual, setManual] = useState<boolean[]>(() => task.checks.map(() => false));
  const [manualOpen, setManualOpen] = useState(false);
  const [verboseCheck, setVerboseCheck] = useState(false);
  const [logSection, setLogSection] = useState<'setup' | 'check' | 'reset' | null>(null);
  const bridge = useLabBridge();
  const runner = useLabRunner(bridge.host);
  const aws = useProgress().settings.aws;
  const live = useProgress().awsLive[task.id];
  /** AWS tasks write {{account}} and {{region}}; the lab's own values go in once they are known. */
  const fill = (text: string) =>
    hasAwsLab
      ? text.replace(/\{\{account\}\}/g, aws.account || 'ACCOUNT').replace(/\{\{region\}\}/g, aws.region || 'REGION')
      : text;

  useEffect(() => {
    saveTaskSession(task.id, { startedAt, hints, solutionSeen: solutionSeenBeforeResult });
  }, [task.id, startedAt, hints, solutionSeenBeforeResult]);

  useEffect(() => {
    if (startedAt === null) return;
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, [startedAt]);

  const elapsed = startedAt === null ? 0 : (now - startedAt) / 1000;
  const budget = task.minutes * 60;

  const start = () => {
    const t = Date.now();
    setStartedAt(t);
    setNow(t);
    setResult(null);
    setHints(0);
    setSolutionOpen(false);
    setSolutionSeenBeforeResult(false);
    setCode('');
    setError('');
  };

  const record = (bits: string) => {
    const seconds = startedAt === null ? 0 : Math.round((Date.now() - startedAt) / 1000);
    update((d) => {
      (d.tasks[task.id] ??= []).push({
        at: new Date().toISOString(),
        bits,
        seconds,
        solutionSeen: solutionSeenBeforeResult,
        hintsUsed: hints,
      });
    });
    setResult(bits);
    if (bitsRatio(bits) === 1) {
      clearTaskSession(task.id);
      setStartedAt(null);
    }
  };

  const submitCode = (raw = code): boolean => {
    const parsed = parseResultCode(raw);
    if (!parsed || parsed.kind !== 'task') {
      setError(`That is not a result line. Paste the line starting with ${resultTag} that "${cmd} check" printed.`);
      return false;
    }
    if (parsed.id !== task.id) {
      setError(`That result is for ${parsed.id}, not this task.`);
      return false;
    }
    if (parsed.bits.length !== task.checks.length) {
      setError(
        `Expected ${task.checks.length} checks but the result has ${parsed.bits.length}. Sync the lab folder to cp1 again so both sides match.`,
      );
      return false;
    }
    setError('');
    setCode('');
    // Present when the check ran from the app, or when output of "<cmd> check --details" was pasted.
    setDetails(parseCheckDetails(raw)[task.id] ?? {});
    record(parsed.bits);
    return true;
  };

  const runSetup = async () => {
    setLogSection('setup');
    // Marked before it runs: a setup that fails halfway can leave resources too.
    if (hasAwsLab) markLive(task.id);
    await runner.run('setup', { id: task.id });
  };

  const runCheck = async () => {
    setLogSection('check');
    const res = await runner.run('check', { id: task.id, verbose: verboseCheck });
    if (res?.ok) submitCode(res.stdout);
    else if (res && new RegExp(`Usage: sudo ${cmd}\\b`).test(`${res.stdout}\n${res.stderr ?? ''}`)) {
      setError('The lab scripts on cp1 are older than this app. Sync the lab folder to cp1 (Settings), then run the check again.');
    }
  };

  const runReset = async () => {
    setLogSection('reset');
    const res = await runner.run('reset', { id: task.id });
    if (hasAwsLab && res?.ok) clearLive(task.id);
  };

  const list = tasks.filter((t) => t.domain === task.domain);
  const idx = list.findIndex((t) => t.id === task.id);
  const next = idx >= 0 ? list[idx + 1] : undefined;
  const lesson = lessons.find((l) => l.competency === task.competency);
  const passedNow = result !== null && bitsRatio(result) === 1;

  return (
    <>
      <PageHeader
        title={task.title}
        sub={
          <>
            <DomainTag id={task.domain} /> {competencyTitle(task.competency)} · <Difficulty level={task.difficulty} /> ·{' '}
            {task.minutes} min budget
          </>
        }
        actions={
          <div className={`timer ${startedAt !== null && elapsed > budget ? 'over' : ''}`} aria-live="off">
            {startedAt === null ? formatClock(budget) : formatClock(elapsed)}
            <span className="muted small"> / {formatClock(budget)}</span>
          </div>
        }
      />

      <section className="card">
        <h2>1. Set up</h2>
        {task.snapshot && (
          <div className="notice warn">
            This task damages the {labNoun} on purpose. Take a snapshot first so you can always get back:{' '}
            <SnapshotHint name={`before-${task.id}`} />.
          </div>
        )}
        {hasAwsLab ? (
          <AwsSetupNote task={task} configured={bridge.configured} available={bridge.available} live={live ? sinceText(live.at) : null} />
        ) : (
          <>
            <LabPowerNote what="this task" />
            <p>
              On <code>cp1</code>:
            </p>
            <Command>{`sudo ${cmd} setup ${task.id}`}</Command>
          </>
        )}
        <div className="actions">
          <button type="button" className="primary" onClick={start}>
            {startedAt === null ? 'Start timer' : 'Restart timer'}
          </button>
          {bridge.configured && (
            <button type="button" disabled={runner.busy} onClick={runSetup}>
              {runner.activeAction === 'setup' ? 'Setting up...' : hasAwsLab ? 'Set up in AWS' : 'Run setup on cp1'}
            </button>
          )}
          {!hasAwsLab && <OpenTerminalButton />}
          {lesson && (
            <span className="muted small">
              New to this? Read <Link to={`/learn/${lesson.id}`}>{lesson.title}</Link> first.
            </span>
          )}
        </div>
        {logSection === 'setup' && (
          <LabLog
            output={runner.output}
            status={runner.status}
            open={runner.status !== 'ok'}
            onClear={() => {
              runner.clear();
              setLogSection(null);
            }}
          />
        )}
      </section>

      <section className="card task-prompt">
        <div className="row-between">
          <h2>Task</h2>
          {hasAwsLab ? (
            <span className="host">
              Solve this in the AWS console or with the AWS CLI: account <code>{aws.account || 'not set up'}</code>, Region{' '}
              <code>{aws.region}</code>
            </span>
          ) : (
            <span className="host">
              Solve this task on host <code>{task.host}</code>
              {task.host !== 'cp1' && (
                <>
                  {' '}
                  (<code>ssh {task.host}</code>)
                </>
              )}
            </span>
          )}
        </div>
        <Markdown>{fill(task.prompt)}</Markdown>
        {task.docs.length > 0 && (
          <p className="muted small">
            {course.docs.offline ? 'Background reading (the exam has no internet):' : 'Docs you may open in the exam:'}{' '}
            {task.docs.map((d, i) => (
              <span key={d.url}>
                {i > 0 && ' · '}
                <a href={d.url} target="_blank" rel="noreferrer">
                  {d.label}
                </a>
              </span>
            ))}
          </p>
        )}
      </section>

      {task.hints.length > 0 && (
        <section className="card">
          <div className="row-between">
            <h2>Hints</h2>
            {hints < task.hints.length && (
              <button type="button" onClick={() => setHints(hints + 1)}>
                Show hint {hints + 1} of {task.hints.length}
              </button>
            )}
          </div>
          {hints === 0 && <p className="muted">Try for a few minutes first. Hints are recorded with your attempt.</p>}
          {task.hints.slice(0, hints).map((h, i) => (
            <div className="hint" key={i}>
              <Markdown>{fill(h)}</Markdown>
            </div>
          ))}
        </section>
      )}

      <section className="card">
        <h2>2. Check</h2>
        {hasAwsLab ? (
          <p>The check reads your resources through the AWS CLI and changes nothing.</p>
        ) : (
          <>
            <p>
              On <code>cp1</code>, then paste the line it prints:
            </p>
            <Command>{`sudo ${cmd} check ${task.id}`}</Command>
          </>
        )}
        {bridge.configured && (
          <div className="actions lab-bar">
            <button type="button" className="primary" disabled={runner.busy} onClick={runCheck}>
              {runner.activeAction === 'check' ? 'Checking...' : hasAwsLab ? 'Check in AWS' : 'Run check on cp1'}
            </button>
            <label className="check small muted">
              <input
                type="checkbox"
                checked={verboseCheck}
                onChange={(e) => setVerboseCheck(e.target.checked)}
              />
              Verbose (-v)
            </label>
          </div>
        )}
        {!hasAwsLab && (
        <div className="paste-row">
          <input
            type="text"
            value={code}
            placeholder={`${resultTag} ${task.id} ${'1'.repeat(task.checks.length)}`}
            aria-label={`Result line from ${cmd} check`}
            onChange={(e) => setCode(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && submitCode()}
          />
          <button type="button" className={bridge.configured ? '' : 'primary'} onClick={() => submitCode()} disabled={!code.trim()}>
            Record result
          </button>
        </div>
        )}
        {error && <p className="error">{error}</p>}
        {logSection === 'check' && (
          <LabLog
            output={runner.output}
            status={runner.status}
            open={verboseCheck || !passedNow || runner.status !== 'ok'}
            onClear={() => {
              runner.clear();
              setLogSection(null);
            }}
          />
        )}

        {result !== null && (
          <div className={`result ${passedNow ? 'pass' : 'fail'}`}>
            <strong>
              {passedNow
                ? `Passed${solutionSeenBeforeResult ? ' (with the solution open, so it counts half)' : ''}`
                : `${[...result].filter((b) => b === '1').length} of ${result.length} checks passed`}
            </strong>
            <CheckResults task={task} bits={result} details={details} />
            {!passedNow && <p className="muted small">Fix what failed and run the check again. The timer is still running.</p>}
          </div>
        )}

        <details open={manualOpen} onToggle={(e) => setManualOpen((e.target as HTMLDetailsElement).open)}>
          <summary className="muted small">No result line? Tick the checks by hand</summary>
          <ul className="checks manual">
            {task.checks.map((c, i) => (
              <li key={i}>
                <label className="check">
                  <input
                    type="checkbox"
                    checked={manual[i]}
                    onChange={(e) => setManual(manual.map((v, j) => (j === i ? e.target.checked : v)))}
                  />
                  {c}
                </label>
              </li>
            ))}
          </ul>
          <button
            type="button"
            onClick={() => {
              setDetails({});
              record(manual.map((v) => (v ? '1' : '0')).join(''));
            }}
          >
            Record these
          </button>
        </details>
      </section>

      <section className="card">
        <div className="row-between">
          <h2>Solution</h2>
          <button
            type="button"
            onClick={() => {
              if (!solutionOpen && !passedNow) setSolutionSeenBeforeResult(true);
              setSolutionOpen(!solutionOpen);
            }}
          >
            {solutionOpen ? 'Hide solution' : 'Show solution'}
          </button>
        </div>
        {!solutionOpen && !passedNow && (
          <p className="muted">Opening the solution before you pass makes this attempt count half. Redo the task later without it.</p>
        )}
        {solutionOpen && <Markdown>{fill(task.solution)}</Markdown>}
      </section>

      <section className="card">
        <h2>3. Clean up</h2>
        {hasAwsLab ? (
          <p>
            Reset deletes everything this task and you created for it{task.cost ? ', so it stops costing money' : ''}.
            {live && <strong> Its resources have been in your account for {sinceText(live.at)}.</strong>}
          </p>
        ) : (
          <Command>{`sudo ${cmd} reset ${task.id}`}</Command>
        )}
        {bridge.configured && (
          <div className="actions lab-bar">
            <button type="button" disabled={runner.busy} onClick={runReset}>
              {runner.activeAction === 'reset' ? 'Resetting...' : hasAwsLab ? 'Reset in AWS' : 'Run reset on cp1'}
            </button>
          </div>
        )}
        {logSection === 'reset' && (
          <LabLog
            output={runner.output}
            status={runner.status}
            open={runner.status !== 'ok'}
            onClear={() => {
              runner.clear();
              setLogSection(null);
            }}
          />
        )}
        {next && (
          <p>
            <Link to={`/tasks/${next.id}`}>Next task: {next.title}</Link>
          </p>
        )}
      </section>

      {attempts.length > 0 && (
        <section className="card">
          <h2>Your attempts</h2>
          <div className="table-wrap">
            <table className="list">
              <thead>
                <tr>
                  <th>When</th>
                  <th>Checks</th>
                  <th>Time</th>
                  <th>Help used</th>
                </tr>
              </thead>
              <tbody>
                {[...attempts].reverse().map((a, i) => (
                  <tr key={i}>
                    <td>{new Date(a.at).toLocaleString()}</td>
                    <td>
                      {[...a.bits].filter((b) => b === '1').length}/{a.bits.length}
                    </td>
                    <td className={a.seconds > budget ? 'over' : ''}>{a.seconds ? formatClock(a.seconds) : 'untimed'}</td>
                    <td className="muted">
                      {[a.hintsUsed ? `${a.hintsUsed} hint${a.hintsUsed > 1 ? 's' : ''}` : '', a.solutionSeen ? 'solution' : '']
                        .filter(Boolean)
                        .join(', ') || 'none'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </>
  );
}

/** What setting up an AWS task means: its cost, the account it goes to, and whether the lab is ready. */
function AwsSetupNote({ task, configured, available, live }: { task: Task; configured: boolean; available: boolean; live: string | null }) {
  const aws = useProgress().settings.aws;
  return (
    <>
      <div className="notice warn">
        <strong>Cost:</strong> {task.cost ?? 'See the task.'} Setup creates resources in AWS account{' '}
        <code>{aws.account || '(not set up)'}</code>, Region <code>{aws.region}</code>. Run <strong>Reset</strong> below when
        you are done.
      </div>
      {live && <p className="small">Set up {live} ago and not reset yet: setting up again starts the task over.</p>}
      {!available && (
        <p className="muted">
          The AWS lab needs the app's local server: start the app with <code>npm start</code>, <code>npm run serve</code> or
          the Windows package.
        </p>
      )}
      {available && !configured && (
        <p>
          Set up the AWS lab first: <Link to="/guide/lab-setup">Lab setup</Link> (costs, account and profile).
        </p>
      )}
    </>
  );
}
