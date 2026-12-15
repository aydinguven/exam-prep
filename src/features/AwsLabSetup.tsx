// Lab setup for a course whose tasks run in the user's own AWS account: what it costs, which
// account and profile, a budget alert, what the labs left in the account, and a complete cleanup.
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { taskById } from '../content';
import { LabLog, type LabLogStatus } from '../components/LabRunner';
import { useLabBridge } from '../lib/labClient';
import { update, useProgress } from '../lib/store';
import {
  DEFAULT_LOGIN_PROFILE,
  PROFILE_RE,
  REGION_RE,
  awsReady,
  clearAllLive,
  fetchAwsIdentity,
  labRegions,
  loginNeedsReplace,
  parseScan,
  runAwsBudget,
  runAwsCleanup,
  runAwsLogin,
  runAwsScan,
  signInUrl,
  sinceText,
  stripScanLine,
  type AwsIdentity,
  type ScanResult,
} from '../lib/awsLab';

const COMMON_REGIONS = ['us-east-1', 'us-east-2', 'us-west-2', 'eu-west-1', 'eu-central-1', 'eu-north-1', 'ap-southeast-1', 'ap-northeast-1'];

type Job = 'identity' | 'login' | 'budget' | 'scan' | 'cleanup';

export function AwsLabSetup() {
  const p = useProgress();
  const bridge = useLabBridge();
  const aws = p.settings.aws;
  const [ident, setIdent] = useState<AwsIdentity | null>(null);
  const [job, setJob] = useState<Job | null>(null);
  const [logOwner, setLogOwner] = useState<Job | null>(null);
  const [output, setOutput] = useState('');
  const [status, setStatus] = useState<LabLogStatus>('idle');
  const [scan, setScan] = useState<ScanResult | null>(null);
  const [phrase, setPhrase] = useState('');
  const [withBudget, setWithBudget] = useState(false);
  const abortRef = useRef<AbortController | null>(null);
  useEffect(() => () => abortRef.current?.abort(), []);

  const live = Object.entries(p.awsLive).sort((a, b) => a[1].at.localeCompare(b[1].at));
  const setAws = (patch: Partial<typeof aws>) => update((d) => Object.assign(d.settings.aws, patch));
  const ready = awsReady(aws);
  const profileOk = PROFILE_RE.test(aws.profile.trim());
  const regionOk = REGION_RE.test(aws.region.trim());

  if (!bridge.available) {
    return (
      <section className="card">
        <h2>AWS lab</h2>
        <p className="muted">
          The AWS lab runs through the app's local server, and this copy of the app has none. Start it with{' '}
          <code>npm start</code> (see INSTALL.md), <code>npm run serve</code> after a build, or the Windows package.
        </p>
      </section>
    );
  }

  const stream = async (which: Job, fn: (onChunk: (t: string) => void, signal: AbortSignal) => Promise<{ ok: boolean; stdout: string; error?: string }>) => {
    if (job) return null;
    const ac = new AbortController();
    abortRef.current = ac;
    setJob(which);
    setLogOwner(which);
    setOutput('');
    setStatus('running');
    try {
      const res = await fn((t) => setOutput((o) => o + t), ac.signal);
      if (!res.ok && res.error) setOutput((o) => (o ? `${o}\n${res.error}` : res.error!));
      setStatus(res.ok ? 'ok' : 'error');
      return res;
    } catch (err) {
      if ((err as Error)?.name !== 'AbortError') {
        setOutput((o) => `${o}\n${(err as Error)?.message ?? err}`);
        setStatus('error');
      } else {
        // Stop was pressed: the server ends the command when the request closes.
        setOutput((o) => `${o}\nStopped.\n`);
        setStatus('idle');
      }
      return null;
    } finally {
      abortRef.current = null;
      setJob(null);
    }
  };

  const checkIdentity = async (profile = aws.profile.trim()) => {
    setJob('identity');
    setIdent(null);
    const res = await fetchAwsIdentity(profile, aws.region.trim());
    setIdent(res);
    setJob(null);
  };

  // The sign-in is stored under a profile name, so an empty field gets one.
  const signIn = async (replace = false) => {
    const profile = aws.profile.trim() || DEFAULT_LOGIN_PROFILE;
    if (profile !== aws.profile) setAws({ profile });
    setIdent(null);
    const res = await stream('login', (onChunk, signal) => runAwsLogin(profile, aws.region.trim(), replace, onChunk, signal));
    if (res?.ok) await checkIdentity(profile);
  };

  const confirmAccount = () => {
    if (!ident?.account) return;
    setAws({ account: ident.account, profile: aws.profile.trim(), region: aws.region.trim() });
  };

  const doScan = async () => {
    const res = await stream('scan', runAwsScan);
    if (res) setScan(parseScan(res.stdout));
  };

  const doCleanup = async () => {
    const res = await stream('cleanup', (onChunk, signal) => runAwsCleanup(withBudget, onChunk, signal));
    if (!res) return;
    const s = parseScan(res.stdout);
    setScan(s);
    setPhrase('');
    if (s && s.found.length === 0) clearAllLive();
  };

  const doBudget = () => stream('budget', (onChunk, signal) => runAwsBudget(aws.budgetEmail.trim(), Number(aws.budgetLimit), onChunk, signal));

  const log = (owner: Job) =>
    logOwner === owner && (output || status === 'running') ? (
      <LabLog
        output={stripScanLine(output)}
        status={status}
        open={status !== 'ok' || (owner !== 'budget' && owner !== 'login')}
        onClear={() => {
          setOutput('');
          setStatus('idle');
          setLogOwner(null);
        }}
      />
    ) : null;

  const steps: { id: string; title: string; done: boolean; body: ReactNode }[] = [
    {
      id: 'costs',
      title: 'Costs and safety',
      done: Boolean(aws.costsAccepted),
      body: (
        <>
          <div className="notice warn">
            <strong>The tasks of this course create real resources in your AWS account, and AWS bills you for them.</strong>
          </div>
          <ul>
            <li>
              Most tasks cost nothing or a few cents. Some create resources that are billed by the hour for as long as they
              exist, even when you are not using them. Every task says what it costs before you set it up.
            </li>
            <li>
              <strong>Use a separate AWS account</strong> for the lab, never one that holds production or company resources.
              Setup, check, reset and cleanup create and delete resources whose names start with <code>examprep-</code>.
            </li>
            <li>Run <strong>Reset</strong> when you finish a task. The app reminds you of tasks whose resources are still there.</li>
            <li>
              <strong>Complete cleanup</strong> at the bottom of this page deletes everything the labs made, in every Region you
              used. Run it when you stop studying, and before you close the account.
            </li>
            <li>
              Do not count on the AWS Free Tier: what it covers depends on your account and changes over time. A budget alert
              (step 3) tells you when costs pass a limit; it does not stop them.
            </li>
            <li>
              The app stores no AWS keys and never sees your password. You sign in on the AWS page in your browser, and the app
              runs your AWS CLI with the profile you name, on this PC only.
            </li>
          </ul>
          {aws.costsAccepted ? (
            <p className="muted small">
              Accepted on {new Date(aws.costsAccepted).toLocaleString()}.{' '}
              <button type="button" className="link small" onClick={() => setAws({ costsAccepted: '' })}>
                Withdraw
              </button>
            </p>
          ) : (
            <label className="check">
              <input type="checkbox" checked={false} onChange={() => setAws({ costsAccepted: new Date().toISOString() })} />I
              understand that these labs create resources in my AWS account, that AWS bills me for them, and that I will reset
              tasks and run the cleanup when I am done.
            </label>
          )}
        </>
      ),
    },
    {
      id: 'account',
      title: 'AWS CLI, profile and account',
      done: ready,
      body: (
        <>
          <p>
            The app runs the <strong>AWS CLI version 2</strong> on this PC. Install it once, then sign in here:
          </p>
          <ul className="small">
            <li>
              Windows: <code>winget install Amazon.AWSCLI</code>. macOS: the installer from the AWS CLI user guide, or{' '}
              <code>brew install awscli</code>. Linux: the zip from the AWS CLI user guide. Signing in from the app needs version
              2.32.0 or newer.
            </li>
            <li>
              Choose a Region and press <strong>Sign in to AWS</strong>. Your browser opens the AWS sign-in page, and you sign in
              there as you do for the AWS console. The sign-in is stored under the profile name in the field (
              <code>{DEFAULT_LOGIN_PROFILE}</code> if you leave it empty) and lasts up to 12 hours. When it has expired, press the button
              again.
            </li>
            <li>
              A profile you already have works too. One that uses IAM Identity Center is signed in through its access portal, and
              one with access keys needs no sign-in.
            </li>
            <li>
              The identity needs to create and delete resources: an administrator of the lab account is simplest. A user who is
              not an administrator also needs the AWS managed policy <code>SignInLocalDevelopmentAccess</code> to sign in this way.
            </li>
          </ul>
          <div className="wizard-fields">
            <label>
              Profile
              <input
                type="text"
                value={aws.profile}
                placeholder="default"
                aria-invalid={!profileOk}
                onChange={(e) => {
                  setIdent(null);
                  setAws({ profile: e.target.value });
                }}
              />
            </label>
            <label>
              Region
              <input
                type="text"
                list="aws-regions"
                value={aws.region}
                aria-invalid={!regionOk}
                onChange={(e) => {
                  setIdent(null);
                  setAws({ region: e.target.value });
                }}
              />
              <datalist id="aws-regions">
                {COMMON_REGIONS.map((r) => (
                  <option key={r} value={r} />
                ))}
              </datalist>
            </label>
          </div>
          {!profileOk && <p className="field-error">A profile name has letters, digits and _ . + = , @ - only.</p>}
          {!regionOk && <p className="field-error">A Region looks like us-east-1 or eu-central-1.</p>}
          <div className="actions">
            <button type="button" className="primary" disabled={job !== null || !profileOk || !regionOk} onClick={() => signIn()}>
              {job === 'login' ? 'Waiting for the sign-in in your browser...' : 'Sign in to AWS'}
            </button>
            {job === 'login' && (
              <button type="button" onClick={() => abortRef.current?.abort()}>
                Stop
              </button>
            )}
            <button type="button" disabled={job !== null || !profileOk || !regionOk} onClick={() => checkIdentity()}>
              {job === 'identity' ? 'Asking AWS...' : 'Check who this profile is'}
            </button>
            <span className="muted small">The check runs aws sts get-caller-identity. It changes nothing.</span>
          </div>
          {logOwner === 'login' && job === 'login' && signInUrl(output) && (
            <p className="small">
              No sign-in page in your browser?{' '}
              <a href={signInUrl(output)!} target="_blank" rel="noreferrer">
                Open the AWS sign-in page
              </a>
              .
            </p>
          )}
          {logOwner === 'login' && job === null && loginNeedsReplace(output) && (
            <div className="actions">
              <button type="button" disabled={!profileOk || !regionOk} onClick={() => signIn(true)}>
                Replace the sign-in
              </button>
              <span className="muted small">
                Signs in again and stores the new sign-in under profile {aws.profile.trim()}. Changes nothing in AWS.
              </span>
            </div>
          )}
          {log('login')}
          {ident && !ident.ok && <pre className="wizard-note wizard-pre">{ident.error}</pre>}
          {ident?.ok && (
            <div className="wizard-note">
              <p>
                {ident.cli} signs in to account <strong>{ident.account}</strong> as <code>{ident.arn}</code>.
              </p>
              {ident.root && (
                <p className="error">
                  This is the account's root user. Use an IAM Identity Center user or an IAM user with administrator rights
                  instead: root credentials should not be used for daily work.
                </p>
              )}
              {aws.account && aws.account !== ident.account && (
                <p className="error">
                  The lab was set up for account {aws.account}. Using this one instead makes the app forget its list of tasks
                  with resources there: clean up the old account first.
                </p>
              )}
              {aws.account !== ident.account && (
                <label className="check">
                  <input type="checkbox" checked={false} onChange={confirmAccount} />
                  Account {ident.account} is a lab account without production resources. Use it for the labs.
                </label>
              )}
            </div>
          )}
          {ready && (
            <p className="muted small">
              Lab account <strong>{aws.account}</strong>, Region <strong>{aws.region}</strong>, profile{' '}
              <strong>{aws.profile || 'default'}</strong>. Every task action first checks that the profile still reaches this
              account, and stops if it does not.
            </p>
          )}
        </>
      ),
    },
    {
      id: 'budget',
      title: 'A budget alert (recommended)',
      done: false,
      body: (
        <>
          <p>
            Creates the AWS Budgets budget <code>examprep-lab-budget</code>: an e-mail when the month's costs of the account pass
            50% or 100% of the limit, or are forecast to pass it. Budgets with alerts are free. Cost data reaches Budgets with a
            delay of hours, so the alert is a safety net, not a brake.
          </p>
          <div className="wizard-fields">
            <label className="wide">
              E-mail for the alerts
              <input type="email" value={aws.budgetEmail} onChange={(e) => setAws({ budgetEmail: e.target.value })} />
            </label>
            <label>
              Monthly limit (USD)
              <input type="number" min={1} max={1000} value={aws.budgetLimit} onChange={(e) => setAws({ budgetLimit: e.target.value })} />
            </label>
          </div>
          <div className="actions">
            <button
              type="button"
              disabled={!ready || job !== null || !aws.budgetEmail.includes('@') || !(Number(aws.budgetLimit) >= 1)}
              onClick={doBudget}
            >
              {job === 'budget' ? 'Creating...' : 'Create or update the budget alert'}
            </button>
          </div>
          {log('budget')}
        </>
      ),
    },
  ];
  const current = steps.find((s) => !s.done && s.id !== 'budget')?.id ?? 'budget';

  return (
    <>
      <section className="card">
        <h2>AWS lab</h2>
        <ol className="wizard-steps">
          {steps.map((s, i) => {
            const open = s.id === current || (s.id === 'budget' && ready) || (s.id === 'account' && ready);
            return (
              <li key={s.id} className={s.done ? 'done' : s.id === current ? 'current' : 'todo'}>
                <div className="wizard-step-head">
                  <span className="wizard-num">{s.done ? '✓' : i + 1}</span>
                  <strong>{s.title}</strong>
                  {s.done && <span className="status-pill good">Done</span>}
                </div>
                {(open || (s.id === 'costs' && !s.done)) && <div className="wizard-step-body">{s.body}</div>}
              </li>
            );
          })}
        </ol>
        {ready && (
          <p className="wizard-note good">
            The AWS lab is ready. Open a task under <Link to="/tasks">Tasks</Link>: each one has Set up, Check and Reset.
          </p>
        )}
      </section>

      <section className="card">
        <h2>What the labs left in your account</h2>
        {live.length === 0 ? (
          <p className="muted">No task has resources in the account, as far as this browser knows.</p>
        ) : (
          <>
            <p>These tasks were set up and not reset. Their resources are probably still there and may cost money:</p>
            <ul>
              {live.map(([id, l]) => (
                <li key={id}>
                  <Link to={`/tasks/${id}`}>{taskById(id)?.title ?? id}</Link>{' '}
                  <span className="muted small">
                    in {l.region}, set up {sinceText(l.at)} ago
                  </span>
                </li>
              ))}
            </ul>
          </>
        )}
        <div className="actions">
          <button type="button" disabled={!ready || job !== null} onClick={doScan}>
            {job === 'scan' ? 'Looking...' : 'Look for lab resources in AWS'}
          </button>
          <span className="muted small">Lists everything named examprep-... in {labRegions(aws).join(', ') || 'your Region'}. Changes nothing.</span>
        </div>
        {scan && logOwner !== 'cleanup' && <ScanList scan={scan} />}
        {log('scan')}
      </section>

      <section className="card">
        <h2>Complete cleanup</h2>
        <p>
          Deletes everything the AWS labs of this app created in account <strong>{aws.account || '(not confirmed yet)'}</strong>:
          it runs the reset of every task of every AWS course in this app, then deletes whatever is still named{' '}
          <code>examprep-...</code> (Auto Scaling groups, launch templates, functions, alarms, log groups, guardrails, prompts,
          trails, topics, queues, tables, endpoints, security groups, stacks, VPCs, buckets with their contents, roles,
          instance profiles and policies), in{' '}
          {labRegions(aws).join(', ') || 'your Region'}. Then it looks again and lists anything left.
        </p>
        <p className="muted small">
          It does not touch anything else. Resources you made under other names, or in Regions the app never used, stay: delete
          those yourself. Deleting a stack with a VPC can take several minutes.
        </p>
        <label className="check small">
          <input type="checkbox" checked={withBudget} onChange={(e) => setWithBudget(e.target.checked)} />
          Also delete the budget alert
        </label>
        <div className="actions">
          <input
            type="text"
            value={phrase}
            placeholder="type delete"
            aria-label="Type delete to confirm"
            onChange={(e) => setPhrase(e.target.value)}
          />
          <button type="button" className="danger" disabled={!ready || job !== null || phrase.trim() !== 'delete'} onClick={doCleanup}>
            {job === 'cleanup' ? 'Cleaning up...' : 'Delete everything the labs made'}
          </button>
          {job === 'cleanup' && (
            <button type="button" onClick={() => abortRef.current?.abort()}>
              Stop
            </button>
          )}
        </div>
        {scan && logOwner === 'cleanup' && job === null && <ScanList scan={scan} after />}
        {log('cleanup')}
      </section>
    </>
  );
}

function ScanList({ scan, after = false }: { scan: ScanResult; after?: boolean }) {
  if (!scan.found.length) {
    return (
      <p className="wizard-note good">
        {after ? 'Done: the account holds nothing from the labs any more.' : 'Nothing from the labs was found.'}
        {scan.problems.length > 0 && ` (${scan.problems.length} service(s) could not be looked at: see the log.)`}
      </p>
    );
  }
  return (
    <div className="wizard-note">
      <p>
        <strong>
          {after ? 'Still there after the cleanup' : 'Found'} ({scan.found.length}):
        </strong>
      </p>
      <ul className="small">
        {scan.found.map((f) => (
          <li key={`${f.region} ${f.kind} ${f.id}`}>
            <span className="muted">{f.region}</span> {f.label}: <code>{f.name}</code>
          </li>
        ))}
      </ul>
      {after && <p className="small">Run the cleanup again, or delete these in the AWS console. The log says why they stayed.</p>}
    </div>
  );
}

/** A warning on the dashboard and the task list while lab tasks may still have resources in AWS. */
export function AwsLiveBanner() {
  const p = useProgress();
  const live = Object.entries(p.awsLive).sort((a, b) => a[1].at.localeCompare(b[1].at));
  if (!live.length) return null;
  const oldest = live[0][1].at;
  return (
    <div className="notice warn">
      <strong>
        {live.length === 1 ? '1 lab task' : `${live.length} lab tasks`} may still have resources in your AWS account
      </strong>{' '}
      (the oldest set up {sinceText(oldest)} ago):{' '}
      {live.map(([id], i) => (
        <span key={id}>
          {i > 0 && ', '}
          <Link to={`/tasks/${id}`}>{taskById(id)?.title ?? id}</Link>
        </span>
      ))}
      . Reset each task when you are done, or <Link to="/guide/lab-setup">run the complete cleanup</Link>.
    </div>
  );
}
