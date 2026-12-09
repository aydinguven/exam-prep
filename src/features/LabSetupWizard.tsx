import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { cmd, course, courses, defaultOsKey, guideLabel, osNameOf } from '../course';
import { LabLog, type LabLogStatus } from '../components/LabRunner';
import { LabPowerCard } from '../components/LabPower';
import { usePower } from '../lib/labPower';
import { parseCreateProgress } from '../lib/createProgress';
import {
  fetchLabState,
  runLabAction,
  runProvisionStep,
  setLabSecret,
  useLab,
  type LabRunResult,
  type LabState,
  type LabVm,
  type LabVmKey,
  type PlatformField,
  type PlatformMeta,
  type ProvisionExtras,
  type ProvisionStep,
  type RemoveTarget,
  type WizardStepId as StepId,
} from '../lib/labClient';
import { update, useProgress, type LabSetupConfig } from '../lib/store';

/** Which part of the page started the command whose output is showing. */
type Owner = StepId | 'snapshots' | 'remove';

const stepTitle = (id: StepId, platform: PlatformMeta): string =>
  ({
    check: `Check ${platform.host}`,
    create: platform.caps.create ? 'Create the three VMs' : 'Prepare the three machines',
    verify: 'Test the nodes and take the first snapshot',
    connect: 'Connect this app to cp1',
  })[id];

const VM_KEYS: LabVmKey[] = ['cp1', 'w1', 'w2'];
const REMOVE_PHRASE = 'remove lab';
const SNAPSHOT_NAME_RE = /^[A-Za-z][A-Za-z0-9_-]{0,39}$/;

const VM_STATUS: Record<LabVm['status'], { text: string; tone: '' | 'good' | 'warn' | 'bad' }> = {
  unknown: { text: 'unknown', tone: 'warn' },
  missing: { text: 'not created', tone: '' },
  foreign: { text: 'taken', tone: 'bad' },
  creating: { text: 'being created', tone: 'warn' },
  incomplete: { text: 'incomplete', tone: 'bad' },
  mismatch: { text: 'other address', tone: 'bad' },
  busy: { text: 'busy', tone: 'warn' },
  present: { text: 'ready', tone: 'good' },
  running: { text: 'running', tone: 'good' },
  stopped: { text: 'stopped', tone: 'warn' },
};

const ipOf = (c: LabSetupConfig, k: LabVmKey) => ({ cp1: c.ipCp1, w1: c.ipW1, w2: c.ipW2 })[k];

/** A VM this app made (or half-made) and may therefore remove. */
const removable = (vm: LabVm | undefined) => Boolean(vm) && !['missing', 'unknown', 'foreign'].includes(vm!.status);

/** The course whose lab cluster this one can reuse, when there is one. */
const sharedLab = courses.find((c) => c.id === course.sharesLabWith) ?? null;

export function LabSetupWizard() {
  const p = useProgress();
  const { bridge, platform, platforms, cfg, ready, labUser } = useLab();
  const readyRef = useRef(ready);
  readyRef.current = ready;
  const [password, setPassword] = useState('');
  const [secretError, setSecretError] = useState('');

  const [lab, setLab] = useState<LabState | null>(null);
  const [loadingState, setLoadingState] = useState(false);
  // Not persisted: the check describes the host right now, so a return visit runs it again.
  const [checked, setChecked] = useState(false);
  const [confirmed, setConfirmed] = useState(false);
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({});

  const [running, setRunning] = useState<Owner | null>(null);
  const [logOwner, setLogOwner] = useState<Owner | null>(null);
  const [output, setOutput] = useState('');
  const [status, setStatus] = useState<LabLogStatus>('idle');

  const [removeSel, setRemoveSel] = useState<RemoveTarget[] | null>(null);
  const [removePhrase, setRemovePhrase] = useState('');
  const [snapName, setSnapName] = useState('');
  const [snapAsk, setSnapAsk] = useState<{ op: 'restore' | 'delete'; name: string } | null>(null);

  const abortRef = useRef<AbortController | null>(null);
  const stateAbortRef = useRef<AbortController | null>(null);
  const cfgRef = useRef(cfg);
  cfgRef.current = cfg;
  const powerOp = usePower().op;

  /** Asks the host what exists. Every "done" mark on this page comes from the answer. */
  const refresh = useCallback(async (override?: LabSetupConfig) => {
    const config = override ?? cfgRef.current;
    if (!override && !readyRef.current) return;
    stateAbortRef.current?.abort();
    const ac = new AbortController();
    stateAbortRef.current = ac;
    setLoadingState(true);
    try {
      const next = await fetchLabState(config, ac.signal);
      if (ac.signal.aborted) return;
      setLab(next);
      if (next.fields) setFieldErrors(next.fields);
    } catch {
      // Aborted: a newer request is on its way.
    } finally {
      if (stateAbortRef.current === ac) {
        stateAbortRef.current = null;
        setLoadingState(false);
      }
    }
  }, []);

  // Also runs when a password is handed over: that is often what makes the lab readable.
  useEffect(() => {
    if (bridge.available && ready) void refresh();
  }, [bridge.available, ready, platform?.hasSecret, refresh]);

  // The VMs changed state, so what this page shows from the host is out of date.
  const prevPowerOp = useRef(powerOp);
  useEffect(() => {
    if (prevPowerOp.current !== null && powerOp === null && bridge.available) void refresh();
    prevPowerOp.current = powerOp;
  }, [bridge.available, powerOp, refresh]);

  useEffect(
    () => () => {
      abortRef.current?.abort();
      stateAbortRef.current?.abort();
    },
    [],
  );

  if (!bridge.available || !platform) {
    return (
      <section className="card">
        <h2>Automatic setup</h2>
        <p className="muted">
          Start the app with <code>npm run dev</code> to create the lab from this page. Otherwise follow the manual
          steps below.
        </p>
      </section>
    );
  }

  const caps = platform.caps;
  const STEPS = platform.steps.map((id) => ({ id, title: stepTitle(id, platform) }));
  const osName = osNameOf(cfg.os);
  const platformBlocked = platform.blockedByOs?.[cfg.os || defaultOsKey] ?? platform.blocked;
  const FIELDS = platform.fields.filter((f) => !f.showFor || f.showFor.values.includes(cfg[f.showFor.key] || defaultOsKey));
  /** What the platform calls a VM: Proxmox its number, the others its name or address. */
  const idOf = (_c: LabSetupConfig, k: LabVmKey) => lab?.vms?.[k]?.id ?? cfg[`id${k[0].toUpperCase()}${k.slice(1)}`] ?? k;
  const templateId = lab?.vms?.template?.id ?? cfg.idTemplate ?? '';

  // ---- What the host says ---------------------------------------------------
  const vms = lab?.reachable ? lab.vms : undefined;
  const cp1Host = `${labUser}@${cfg.ipCp1}`;
  const createRunning = lab?.create === 'running';
  const allRunning = Boolean(vms) && VM_KEYS.every((k) => vms![k].status === 'running');
  const blocking = vms
    ? VM_KEYS.filter((k) => ['incomplete', 'foreign', 'mismatch', 'stopped', 'unknown'].includes(vms[k].status))
    : [];
  const templateBlocked = vms?.template ? ['foreign', 'incomplete', 'unknown'].includes(vms.template.status) : false;
  const hasFresh = Boolean(lab?.snapshots?.some((s) => s.name === 'fresh-vms' && s.on.length === 3));
  const nodesOk = Boolean(lab?.nodes?.w1 && lab?.nodes?.w2);
  const confMismatch = Boolean(lab?.confMismatch);

  // Running VMs are not enough: a run that died while configuring them leaves them up but unusable.
  const createBroken = lab?.create === 'failed' || lab?.create === 'interrupted';
  // Machines the app did not make are only "prepared" once cp1 reaches the workers by name.
  const createDone = allRunning && !createRunning && !createBroken && (caps.create || nodesOk);
  // Once the course command is installed the lab is past its first snapshot; deleting fresh-vms later must not undo the step.
  const verifyDone = createDone && nodesOk && (hasFresh || lab?.nodes?.cliInstalled === true);
  const connectDone =
    (platform.steps.includes('verify') ? verifyDone : createDone) &&
    lab?.nodes?.cliInstalled === true &&
    p.settings.labHost.trim() === cp1Host;
  const doneMap: Record<StepId, boolean> = {
    check: checked || createDone || createRunning,
    create: createDone,
    verify: verifyDone,
    connect: connectDone,
  };
  const current = STEPS.find((s) => !doneMap[s.id])?.id ?? null;
  const busy = running !== null;

  const advancedChanged = FIELDS.some((f) => f.advanced && cfg[f.key] !== f.def);

  /** The answers describe a different lab now, so what was read or confirmed no longer applies. */
  const forgetHost = () => {
    setConfirmed(false);
    setChecked(false);
    setLab(null);
    setRemoveSel(null);
  };
  const setField = (key: string, value: string) => {
    setFieldErrors((e) => {
      const { [key]: _, ...rest } = e;
      return rest;
    });
    forgetHost();
    update((d) => void (d.settings.labSetup[key] = value));
  };
  const setPlatform = (id: string) => {
    setFieldErrors({});
    forgetHost();
    clearLog();
    setPassword('');
    setSecretError('');
    update((d) => void (d.settings.labSetup.platform = id));
  };
  const savePassword = async (value: string) => {
    setSecretError((await setLabSecret(platform.id, value)) ?? '');
    setPassword('');
    forgetHost();
  };

  // ---- Running commands -----------------------------------------------------
  const append = (chunk: string) => setOutput((prev) => prev + chunk);

  /** Runs commands in order, streaming into the log under `owner`, then re-reads the host state. */
  const runOp = async (owner: Owner, parts: (() => Promise<LabRunResult>)[]): Promise<boolean> => {
    if (abortRef.current) return false;
    abortRef.current = new AbortController();
    setRunning(owner);
    setLogOwner(owner);
    setOutput('');
    setStatus('running');
    setFieldErrors({});
    let ok = true;
    try {
      for (const part of parts) {
        const res = await part();
        if (!res.ok) {
          if (res.fields) setFieldErrors(res.fields);
          if (res.error) append(res.error + '\n');
          ok = false;
          break;
        }
      }
      setStatus(ok ? 'ok' : 'error');
    } catch (err) {
      ok = false;
      if ((err as Error)?.name !== 'AbortError') {
        append(((err as Error)?.message || 'Command failed.') + '\n');
        setStatus('error');
      }
    } finally {
      abortRef.current = null;
      setRunning(null);
    }
    void refresh();
    return ok;
  };

  const provision = (step: ProvisionStep, extras?: ProvisionExtras) => () =>
    runProvisionStep(step, cfg, append, abortRef.current?.signal, extras);

  const runCheck = async () => setChecked(await runOp('check', [provision('preflight')]));
  const runCreate = () => runOp('create', [provision('create')]);
  const attachCreate = () => runOp('create', [provision('create-attach')]);
  const runVerify = () => runOp('verify', [provision('verify'), provision('snapshot')]);
  const runConnect = () =>
    runOp('connect', [
      () => {
        update((d) => void (d.settings.labHost = cp1Host));
        append(`Saved ${cp1Host} as the lab connection in Settings.\nCopying lab/ to cp1 and installing the ${cmd} command ...\n`);
        return runLabAction({ host: cp1Host, action: 'sync' }, append, abortRef.current?.signal);
      },
    ]);

  const clearLog = () => {
    setOutput('');
    setStatus('idle');
    setLogOwner(null);
  };
  const logFor = (owner: Owner, open = true) =>
    logOwner === owner && <LabLog output={output} status={status} label="Output" open={open} onClear={clearLog} />;

  // ---- Step bodies ----------------------------------------------------------
  const missing = vms ? VM_KEYS.filter((k) => vms[k].status === 'missing') : VM_KEYS;
  const progress =
    logOwner === 'create' && output
      ? parseCreateProgress(
          output,
          caps.template ? templateId : '',
          VM_KEYS.map((k) => ({ key: k, id: idOf(cfg, k), ip: ipOf(cfg, k) })),
        )
      : null;

  const blocked = blocking.length > 0 || templateBlocked || confMismatch;
  // A lab already exists on the host but this browser holds other settings (a new browser, or
  // defaults never changed). Taking over the host's settings is the fix; removing the lab is not.
  const hostConf = lab?.hostConf ?? null;
  const formDiffers = Boolean(hostConf) && (Object.keys(hostConf!) as (keyof typeof hostConf)[]).some((k) => hostConf![k] !== cfg[k as keyof LabSetupConfig]);
  const adoptHostConf = () => {
    if (!hostConf) return;
    const next = { ...cfg, ...hostConf };
    setFieldErrors({});
    setConfirmed(false);
    setChecked(false);
    setRemoveSel(null);
    setLab(null);
    update((d) => void (d.settings.labSetup = next));
    void refresh(next);
  };
  const adoptNote = caps.adopt && formDiffers && !createRunning && (
    <div className="wizard-note">
      <p>
        A lab already exists on {platform.host}, made with other settings than this form shows:{' '}
        <code>cp1</code> {hostConf!.ipCp1}, <code>w1</code> {hostConf!.ipW1}, <code>w2</code> {hostConf!.ipW2}, gateway{' '}
        {hostConf!.gateway}.
      </p>
      <div className="actions">
        <button type="button" className="primary" disabled={busy} onClick={adoptHostConf}>
          Use the existing lab's settings
        </button>
      </div>
    </div>
  );

  const blockNote = blocked && !createRunning && !formDiffers && (
    <>
      <p className="wizard-note">
        {confMismatch && (
          <>
            The host has a <code>lab.conf</code> from an earlier run with different VM ids or addresses than
            this form. Change the form to match the existing lab.{' '}
          </>
        )}
        {templateBlocked && vms?.template && <>Image: {vms.template.detail || 'its state could not be read'}. </>}
        {vms &&
          blocking.map((k) => (
            <span key={k}>
              <code>{k}</code> ({vms[k].id}):{' '}
              {vms[k].status === 'stopped'
                ? 'exists but is stopped. Start it with Start lab below, or remove it.'
                : vms[k].status === 'unknown'
                  ? `${vms[k].detail || 'its state could not be read'}.`
                  : `${vms[k].detail}.`}{' '}
            </span>
          ))}
      </p>
      {blocking.some((k) => vms && removable(vms[k])) && (
        <p className="muted small">
          Use <strong>Remove lab VMs</strong> below to clear these away, then create them again.
        </p>
      )}
    </>
  );

  const createBody = createRunning ? (
    <>
      <p className="small">
        {caps.detached ? (
          <>
            <code>create-lab.sh</code> is running on {platform.host} right now.
          </>
        ) : (
          <>The {caps.create ? 'create' : 'prepare'} run is going right now, on this PC's dev server.</>
        )}
      </p>
      <div className="actions">
        <button type="button" className="primary" disabled={busy} onClick={attachCreate}>
          {running === 'create' ? 'Following...' : 'Show progress'}
        </button>
      </div>
    </>
  ) : blocked ? (
    <p className="muted small">Something on the host is in the way; see the note above the steps.</p>
  ) : (
    <>
      {createBroken && (
        <p className="wizard-note">
          The last run {lab?.create === 'failed' ? 'ended with an error' : 'was cut off'}, so the VMs may not be fully
          set up. Running it again is safe: it finishes what is missing.{' '}
          <button type="button" className="link" disabled={busy} onClick={attachCreate}>
            Show its output
          </button>
        </p>
      )}
      {caps.create ? (
        <>
          <p className="small">This will, on {platform.host}:</p>
          <ul className="small wizard-summary">
            <li>
              {vms?.template?.status === 'present' ? (
                <>
                  Reuse the {osName} image already there (<code>{templateId}</code>).
                </>
              ) : (
                <>
                  {cfg.osImage && !/^https?:/.test(cfg.osImage)
                    ? `Take the ${osName} image you named`
                    : `Download the ${osName} cloud image (several hundred MB)`}{' '}
                  and keep it as <code>{templateId}</code>.
                </>
              )}
            </li>
            {VM_KEYS.map((k) => (
              <li key={k}>
                {missing.includes(k) ? (
                  <>
                    Create and start <code>{k}</code> as <code>{idOf(cfg, k)}</code> at <code>{ipOf(cfg, k)}</code>: 2
                    vCPU, 4 GB memory, 30 GB disk.
                  </>
                ) : (
                  <>
                    <code>{k}</code> (<code>{idOf(cfg, k)}</code>) already exists: it is kept, not recreated. Its lab
                    ssh key and host names are refreshed.
                  </>
                )}
              </li>
            ))}
          </ul>
          <p className="muted small">
            Takes 5 to 15 minutes.{' '}
            {caps.detached
              ? `It runs on ${platform.host}, so it continues if you leave this page.`
              : 'It runs from this PC: you can leave this page, but keep npm run dev going until it is done.'}
          </p>
        </>
      ) : (
        <p className="small">
          This logs in to the three machines and gives them the names <code>cp1</code>, <code>w1</code> and{' '}
          <code>w2</code> (host name and <code>/etc/hosts</code>) and a shared ssh key so they can reach each other. A
          machine that already runs Kubernetes keeps its host name. Nothing else is changed.
        </p>
      )}
      <label className="wizard-confirm small">
        <input type="checkbox" checked={confirmed} disabled={busy} onChange={(e) => setConfirmed(e.target.checked)} />
        {!caps.create
          ? 'Yes, prepare these three machines.'
          : missing.length === 0
            ? 'Yes, run it again to finish setting up the existing VMs.'
            : `Yes, create ${missing.length === 3 ? 'these three VMs' : `the ${missing.length} missing VM${missing.length === 1 ? '' : 's'}`} on ${platform.host}.`}
      </label>
      <div className="actions">
        <button type="button" className="primary" disabled={busy || !confirmed || !vms} onClick={runCreate}>
          {running === 'create' ? 'Working...' : !caps.create ? 'Prepare the machines' : missing.length === 0 ? 'Run create again' : 'Create the lab'}
        </button>
        {!vms && <span className="muted small">Waiting for the host's state.</span>}
      </div>
    </>
  );

  const body: Record<StepId, ReactNode> = {
    check: (
      <>
        <p className="muted small">
          Read-only. Confirms this PC can reach {platform.host} and that the settings above are usable. Nothing is
          created or changed.
        </p>
        <div className="actions">
          <button type="button" className="primary" disabled={busy || !ready} onClick={runCheck}>
            {running === 'check' ? 'Checking...' : 'Check'}
          </button>
        </div>
      </>
    ),
    create: createBody,
    verify: (
      <>
        <p className="muted small">
          Logs in to <code>{cp1Host}</code> from this PC, checks that <code>cp1</code> reaches <code>w1</code> and{' '}
          <code>w2</code> by name, then saves the snapshot <code>fresh-vms</code> of all three VMs.
        </p>
        {lab?.nodesError && <pre className="wizard-note wizard-pre">{lab.nodesError}</pre>}
        <div className="actions">
          <button type="button" className="primary" disabled={busy} onClick={runVerify}>
            {running === 'verify' ? 'Working...' : 'Test and snapshot'}
          </button>
        </div>
      </>
    ),
    connect: (
      <>
        <p className="muted small">
          Saves <code>{cp1Host}</code> as the lab connection, copies <code>lab/</code> to <code>cp1</code> and installs
          the <code>{cmd}</code> command, so task pages can run setup and checks for you.
        </p>
        <div className="actions">
          <button type="button" className="primary" disabled={busy} onClick={runConnect}>
            {running === 'connect' ? 'Connecting...' : 'Connect and sync'}
          </button>
        </div>
      </>
    ),
  };

  const renderField = (f: PlatformField) => (
    <label key={f.key} className={f.wide ? 'wide' : undefined}>
      {f.label}
      {f.options ? (
        <select value={cfg[f.key] || f.def} disabled={busy} onChange={(e) => setField(f.key, e.target.value)}>
          {f.options.map((o) => (
            <option key={o.value} value={o.value}>
              {o.label}
            </option>
          ))}
        </select>
      ) : (
      <input
        type="text"
        value={cfg[f.key] ?? ''}
        placeholder={f.hint}
        disabled={busy}
        spellCheck={false}
        aria-invalid={fieldErrors[f.key] ? true : undefined}
        onChange={(e) => setField(f.key, e.target.value)}
        onBlur={() => {
          if (!lab && !loadingState && ready) void refresh();
        }}
      />
      )}
      {fieldErrors[f.key] && <span className="field-error">{fieldErrors[f.key]}</span>}
    </label>
  );

  // ---- Snapshots and removal ------------------------------------------------
  const labExists = Boolean(vms) && VM_KEYS.every((k) => ['running', 'stopped', 'busy'].includes(vms![k].status));
  const removableKeys: RemoveTarget[] = vms
    ? ([...VM_KEYS, 'template'] as RemoveTarget[]).filter((k) => caps.destroy && removable(vms[k]))
    : [];
  const brokenKeys = removableKeys.filter((k) => vms && ['incomplete', 'mismatch'].includes(vms[k]!.status));
  const defaultSel = brokenKeys.length ? brokenKeys : removableKeys.filter((k) => k !== 'template');
  const selected = (removeSel ?? defaultSel).filter((k) => removableKeys.includes(k));

  const runRemove = async () => {
    const ips = selected.filter((k): k is LabVmKey => k !== 'template').map((k) => ipOf(cfg, k));
    const ok = await runOp('remove', [provision('destroy', { targets: selected, confirm: removePhrase.trim() })]);
    setRemovePhrase('');
    setRemoveSel(null);
    if (ok && ips.length) {
      append(
        `\nIf you create these VMs again, this PC will refuse their new host keys until you forget the old ones in PowerShell:\n${ips.map((ip) => `  ssh-keygen -R ${ip}`).join('\n')}\n`,
      );
    }
  };

  const runSnap = async (op: 'save' | 'restore' | 'delete', name: string) => {
    setSnapAsk(null);
    const ok = await runOp('snapshots', [
      provision(`snap-${op}`, { name, confirm: op === 'restore' ? name : undefined }),
    ]);
    if (ok && op === 'save') setSnapName('');
  };

  return (
    <>
      <section className="card wizard">
        <div className="row-between">
          <h2>Automatic setup</h2>
          <button type="button" disabled={busy || loadingState || !ready} onClick={() => void refresh()}>
            {loadingState ? 'Reading...' : 'Refresh'}
          </button>
        </div>
        <p className="muted">
          {sharedLab ? (
            <>
              Only for a new lab: if you reuse the {sharedLab.name} cluster, skip this box and go to{' '}
              <Link to={`/guide/${course.clusterGuide}`}>{guideLabel(course.clusterGuide)}</Link>. Otherwise fill in your
              network, then run the four steps. This does the same as the manual steps further down, from this PC,
              with its own VMs, so it never touches another lab.
            </>
          ) : (
            <>
              Fill in your network, then run the four steps. This does the same as the manual steps further down, from
              this PC.{course.userBuildsCluster && ' You still build Kubernetes yourself afterwards.'}
            </>
          )}
        </p>
        {bridge.publicKey === null && (
          <p className="wizard-note">
            This PC has no ssh key yet. Create one in PowerShell with <code>ssh-keygen -t ed25519</code> (accept the
            defaults), then reload this page.
          </p>
        )}

        <div className="wizard-fields">
          <label className="wide">
            Where the lab VMs live
            <select value={platform.id} disabled={busy} onChange={(e) => setPlatform(e.target.value)}>
              {platforms.map((m) => (
                <option key={m.id} value={m.id}>
                  {m.label}
                </option>
              ))}
            </select>
          </label>
        </div>
        <p className="muted small">{platform.intro}</p>
        {platformBlocked && <div className="notice warn small">{platformBlocked}</div>}
        <div className="wizard-fields">
          {FIELDS.filter((f) => !f.advanced).map(renderField)}
          {platform.secret && (
            <label className="wide">
              {platform.secret.label}
              {platform.secret.optional && " (leave empty to log in with this PC's ssh key)"}
              <span className="secret-row">
                <input
                  type="password"
                  value={password}
                  autoComplete="off"
                  disabled={busy}
                  placeholder={platform.hasSecret ? 'held by the dev server until it stops' : ''}
                  onChange={(e) => setPassword(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' && password) void savePassword(password);
                  }}
                />
                <button type="button" disabled={busy || !password} onClick={() => void savePassword(password)}>
                  Use this password
                </button>
                {platform.hasSecret && (
                  <button type="button" disabled={busy} onClick={() => void savePassword('')}>
                    Forget it
                  </button>
                )}
              </span>
              <span className="muted small">
                Not saved in the browser or in your progress file: it is handed to the dev server on this PC, which keeps
                it in memory only. After restarting <code>npm run dev</code>, enter it again.
              </span>
              {secretError && <span className="field-error">{secretError}</span>}
            </label>
          )}
        </div>
        <details
          className="wizard-advanced"
          open={advancedChanged || FIELDS.some((f) => f.advanced && fieldErrors[f.key]) || undefined}
        >
          <summary className="small muted">{platform.advancedSummary ?? 'More settings (defaults fit most installs)'}</summary>
          <div className="wizard-fields">{FIELDS.filter((f) => f.advanced).map(renderField)}</div>
        </details>
        {platform.fieldsHint && <p className="muted small">{platform.fieldsHint}</p>}

        <HostStrip lab={lab} loading={loadingState} hasHost={ready} hostName={platform.host} />
        {adoptNote}
        {blockNote}

        <ol className="wizard-steps">
          {STEPS.map((s, i) => {
            const isDone = doneMap[s.id];
            const isCurrent = s.id === current;
            return (
              <li key={s.id} className={isDone ? 'done' : isCurrent ? 'current' : 'todo'}>
                <div className="wizard-step-head">
                  <span className="wizard-num">{isDone ? '✓' : i + 1}</span>
                  <strong>{s.title}</strong>
                  {isDone && <span className="status-pill good">Done</span>}
                  {isDone && !busy && s.id === 'check' && (
                    <button type="button" className="link small" onClick={runCheck}>
                      Check again
                    </button>
                  )}
                </div>
                {isCurrent && <div className="wizard-step-body">{body[s.id]}</div>}
                {s.id === 'create' && progress && (
                  <ul className="wizard-progress">
                    {progress.items.map((item) => (
                      <li key={item.key} className={item.phase}>
                        <span className="wizard-progress-mark" aria-hidden="true">
                          {item.phase === 'done' ? '✓' : item.phase === 'error' ? '✕' : item.phase === 'working' ? '•' : '·'}
                        </span>
                        <strong>{item.label}</strong>
                        <span>{item.text}</span>
                      </li>
                    ))}
                    {progress.error && <li className="error">{progress.error}</li>}
                  </ul>
                )}
                {logFor(s.id, s.id === 'check' || (s.id === 'create' ? status === 'error' : !isDone))}
              </li>
            );
          })}
        </ol>

        {current === null && (
          <p className="wizard-note good">
            The lab is ready and connected. Next: <Link to={`/guide/${course.clusterGuide}`}>{guideLabel(course.clusterGuide)}</Link>.
          </p>
        )}
      </section>

      <LabPowerCard />

      {labExists && caps.snapshots && (
        <section className="card">
          <h2>Snapshots</h2>
          <p className="muted">
            Taken and restored for all three VMs together. Restoring throws away everything done since that snapshot.
          </p>
          {lab?.snapshots == null ? (
            <p className="wizard-note">The host did not return a snapshot list, so none are shown. Try Refresh.</p>
          ) : lab.snapshots.length === 0 ? (
            <p className="muted small">No snapshots yet.</p>
          ) : (
            <table className="snap-table">
              <tbody>
                {lab.snapshots.map((s) => {
                  const asking = snapAsk?.name === s.name ? snapAsk.op : null;
                  return (
                    <tr key={s.name}>
                      <td>
                        <code>{s.name}</code>
                      </td>
                      <td className="muted small">
                        {s.time ? new Date(s.time * 1000).toLocaleString() : ''}
                        {s.on.length < 3 && <span className="status-pill warn after-btn">only on {s.on.join(', ')}</span>}
                      </td>
                      <td className="snap-actions">
                        {asking ? (
                          <>
                            <span className="small">
                              {asking === 'restore'
                                ? 'Roll all three VMs back? Work since then is lost.'
                                : 'Delete this snapshot?'}
                            </span>
                            <button type="button" className="danger" disabled={busy} onClick={() => runSnap(asking, s.name)}>
                              {asking === 'restore' ? 'Roll back' : 'Delete'}
                            </button>
                            <button type="button" onClick={() => setSnapAsk(null)}>
                              Cancel
                            </button>
                          </>
                        ) : (
                          <>
                            <button
                              type="button"
                              disabled={busy || confMismatch || s.on.length < 3}
                              onClick={() => setSnapAsk({ op: 'restore', name: s.name })}
                            >
                              Restore
                            </button>
                            <button
                              type="button"
                              disabled={busy || confMismatch}
                              onClick={() => setSnapAsk({ op: 'delete', name: s.name })}
                            >
                              Delete
                            </button>
                          </>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          )}
          <div className="filters snap-new">
            <label>
              New snapshot
              <input
                type="text"
                value={snapName}
                placeholder="clean-cluster"
                spellCheck={false}
                disabled={busy}
                onChange={(e) => setSnapName(e.target.value)}
              />
            </label>
            <button
              type="button"
              className="primary"
              disabled={busy || confMismatch || !SNAPSHOT_NAME_RE.test(snapName.trim())}
              onClick={() => runSnap('save', snapName.trim())}
            >
              {running === 'snapshots' ? 'Working...' : 'Save snapshot'}
            </button>
          </div>
          {snapName.trim() && !SNAPSHOT_NAME_RE.test(snapName.trim()) && (
            <p className="field-error small">Letters, digits, - and _, starting with a letter.</p>
          )}
          {logFor('snapshots')}
        </section>
      )}

      {(removableKeys.length > 0 || logOwner === 'remove') && (
        <section className="card">
          <details open={brokenKeys.length > 0 || logOwner === 'remove' || undefined}>
            <summary>
              <strong>Remove lab VMs</strong>
            </summary>
            <p className="muted">
              Deletes the chosen VMs with their disks and snapshots. This cannot be undone. Use it to clear away a
              half-made VM, or to start the lab again from nothing.
              {createRunning && ' The running create is stopped first.'}
            </p>
            <div className="remove-list">
              {removableKeys.map((k) => (
                <label key={k} className="wizard-confirm small">
                  <input
                    type="checkbox"
                    checked={selected.includes(k)}
                    disabled={busy}
                    onChange={(e) => setRemoveSel(e.target.checked ? [...selected, k] : selected.filter((x) => x !== k))}
                  />
                  <span>
                    <code>{k === 'template' ? 'image' : k}</code> ({vms![k]!.id}), {VM_STATUS[vms![k]!.status].text}
                    {k === 'template' && ': keep it to skip the 600 MB download next time'}
                  </span>
                </label>
              ))}
            </div>
            {removableKeys.length > 0 && (
              <div className="filters snap-new">
                <label>
                  Type "{REMOVE_PHRASE}" to confirm
                  <input
                    type="text"
                    value={removePhrase}
                    spellCheck={false}
                    autoComplete="off"
                    disabled={busy}
                    onChange={(e) => setRemovePhrase(e.target.value)}
                  />
                </label>
                <button
                  type="button"
                  className="danger"
                  disabled={busy || selected.length === 0 || removePhrase.trim() !== REMOVE_PHRASE}
                  onClick={runRemove}
                >
                  {running === 'remove' ? 'Removing...' : `Remove ${selected.length} selected`}
                </button>
              </div>
            )}
            {logFor('remove')}
          </details>
        </section>
      )}
    </>
  );
}

/** One line saying what the host reported, so every "done" mark above has a visible source. */
function HostStrip({ lab, loading, hasHost, hostName }: { lab: LabState | null; loading: boolean; hasHost: boolean; hostName: string }) {
  if (!hasHost) return null;
  if (!lab) {
    return (
      <p className="host-strip muted small">
        {loading ? `Reading the state of ${hostName}...` : 'State not read yet.'}
      </p>
    );
  }
  if (!lab.reachable || !lab.vms) {
    return (
      <div className="host-strip">
        <p className="small">
          <span className="status-pill bad">Host state unknown</span> Steps cannot be marked done until the host
          answers.
        </p>
        {lab.error && <pre className="wizard-note wizard-pre">{lab.error}</pre>}
      </div>
    );
  }
  const vms = lab.vms;
  const cli = lab.nodes?.cliInstalled;
  const unclear =
    Object.values(vms).some((v) => v?.status === 'unknown') || lab.snapshots === null || lab.create === 'unknown';
  return (
    <>
    <p className="host-strip small">
      <span className="muted">On {lab.host || 'the host'}:</span>
      {loading && <span className="status-pill warn">updating, takes a few seconds</span>}
      {(['template', 'cp1', 'w1', 'w2'] as const).map((k) => {
        const vm = vms[k];
        return vm ? (
        <span key={k} className="host-vm" title={vm.detail || undefined}>
          {k === 'template' ? 'image' : k} <span className={`status-pill ${VM_STATUS[vm.status].tone}`}>{VM_STATUS[vm.status].text}</span>
        </span>
        ) : null;
      })}
      {lab.create === 'running' && <span className="status-pill warn">create running</span>}
      {lab.create === 'failed' && <span className="status-pill bad">last create failed</span>}
      {lab.create === 'interrupted' && <span className="status-pill bad">last create interrupted</span>}
      {lab.nodes && (
        <span className="host-vm">
          {cmd} on cp1{' '}
          <span className={`status-pill ${cli ? 'good' : cli === false ? '' : 'warn'}`}>
            {cli ? 'installed' : cli === false ? 'not installed' : 'unknown'}
          </span>
        </span>
      )}
    </p>
    {unclear && lab.raw !== undefined && (
      <details className="small">
        <summary className="muted">Part of the host's answer could not be understood. Show what it said</summary>
        <pre className="lab-log">{lab.raw || '(nothing)'}</pre>
      </details>
    )}
    </>
  );
}
