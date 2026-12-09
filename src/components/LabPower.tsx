import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { course, hasCluster } from '../course';
import { useLab } from '../lib/labClient';
import {
  clearPowerLog,
  derivePower,
  forgetPowerState,
  lastLine,
  powerSnapshot,
  refreshPower,
  runPower,
  usePower,
  type Power,
} from '../lib/labPower';
import { LabLog } from './LabRunner';

const STALE_MS = 60_000;

const PILL: Record<Power, { text: string; tone: string }> = {
  unknown: { text: 'checking', tone: 'warn' },
  unavailable: { text: 'unknown', tone: 'bad' },
  on: { text: 'running', tone: 'good' },
  off: { text: 'off', tone: '' },
  partial: { text: 'partly on', tone: 'warn' },
};

function useLabPower() {
  const { bridge, platform, cfg, ready } = useLab();
  const st = usePower();
  const { power, reason } = derivePower(st.lab);
  return {
    cfg,
    st,
    power,
    reason,
    /** The platform can start and stop VMs, and enough is filled in to ask it. */
    enabled: ready && platform?.caps.power === true,
    canPower: platform?.caps.power === true,
    hostName: platform?.host ?? 'the host',
    bridgeAvailable: bridge.available,
    start: () => runPower(cfg, 'on'),
    stop: () => runPower(cfg, 'off'),
    refresh: () => refreshPower(cfg),
  };
}

/** Sidebar control: always mounted, so it is also what keeps the power state fresh. */
export function LabPowerNav() {
  const lp = useLabPower();
  const [asking, setAsking] = useState(false);
  const cfgKey = JSON.stringify(lp.cfg);

  // Re-read when the lab settings change (cfgKey stands for lp.cfg), but only once typing has
  // paused: every read is an ssh login, and a half-typed address is some other machine.
  const firstRun = useRef(true);
  useEffect(() => {
    if (!firstRun.current) forgetPowerState();
    const immediate = firstRun.current;
    firstRun.current = false;
    if (!lp.enabled) return;
    const t = setTimeout(() => void refreshPower(lp.cfg), immediate ? 0 : 1500);
    const onFocus = () => {
      const now = powerSnapshot();
      if (!now.loading && now.readAt && Date.now() - now.readAt > STALE_MS) void refreshPower(lp.cfg);
    };
    window.addEventListener('focus', onFocus);
    return () => {
      clearTimeout(t);
      window.removeEventListener('focus', onFocus);
    };
  }, [lp.enabled, cfgKey]);

  // A platform that cannot start or stop VMs has nothing to show here.
  if (!lp.bridgeAvailable || !lp.canPower) return null;
  if (!lp.enabled) {
    return (
      <div className="lab-power">
        <span className="muted small">Lab power</span>
        <Link className="small" to="/guide/lab-setup">
          Finish Lab setup
        </Link>
      </div>
    );
  }

  const { st, power } = lp;
  const pill = st.op ? { text: st.op === 'on' ? 'starting' : 'shutting down', tone: 'warn' } : PILL[power];
  return (
    <div className="lab-power">
      <div className="lab-power-head">
        <span className="small">Lab VMs</span>
        <span className={`status-pill ${pill.tone}`} title={lp.reason || undefined}>
          {pill.text}
        </span>
        <button
          type="button"
          className="link small"
          title={`Ask ${lp.hostName} again`}
          disabled={st.loading || st.op !== null}
          onClick={() => void lp.refresh()}
        >
          {st.loading ? '...' : '↻'}
        </button>
      </div>
      {st.op ? (
        <span className="muted small lab-power-line">{lastLine(st.output) || 'Connecting ...'}</span>
      ) : asking ? (
        <div className="lab-power-actions">
          <span className="small">Shut down cp1, w1 and w2?</span>
          <button
            type="button"
            className="danger"
            onClick={() => {
              setAsking(false);
              void lp.stop();
            }}
          >
            Shut down
          </button>
          <button type="button" onClick={() => setAsking(false)}>
            Cancel
          </button>
        </div>
      ) : (
        <div className="lab-power-actions">
          {(power === 'off' || power === 'partial') && (
            <button type="button" className="primary" onClick={() => void lp.start()}>
              {power === 'off' ? 'Start lab' : 'Start the rest'}
            </button>
          )}
          {(power === 'on' || power === 'partial') && (
            <button type="button" onClick={() => setAsking(true)}>
              Shut down
            </button>
          )}
        </div>
      )}
      {!st.op && st.status === 'error' && (
        <span className="small error lab-power-line">
          {lastLine(st.output) || 'Failed.'} <Link to="/guide/lab-setup">Details</Link>
        </span>
      )}
      {!st.op && power === 'unavailable' && st.status !== 'error' && (
        <span className="small error lab-power-line">
          {lp.reason.split('\n')[0]} <Link to="/guide/lab-setup">Lab setup</Link>
        </span>
      )}
    </div>
  );
}

/** For pages that need the cluster: says so when the VMs are off, with a button to start them. */
export function LabPowerNote({ what = 'this' }: { what?: string }) {
  const lp = useLabPower();
  if (!lp.enabled) return null;
  const { st, power } = lp;
  if (st.op === 'on') {
    return (
      <p className="wizard-note small">
        Starting the lab: {lastLine(st.output) || 'connecting ...'}
      </p>
    );
  }
  if (st.op === 'off') return <p className="wizard-note small">The lab is shutting down.</p>;
  if (power !== 'off' && power !== 'partial') return null;
  return (
    <div className="wizard-note small lab-power-note">
      <span>
        {power === 'off' ? 'The lab VMs are off.' : 'Some lab VMs are off.'} Start them before you run {what}; it takes
        a few minutes until every node is Ready.
      </span>
      <button type="button" className="primary" onClick={() => void lp.start()}>
        Start lab
      </button>
    </div>
  );
}

/** How to save a snapshot called `name` on the platform in use, for pages that tell the user to take one. */
export function SnapshotHint({ name }: { name: string }) {
  const { bridge, platform } = useLab();
  if (bridge.available && platform && !platform.caps.snapshots) {
    return (
      <>
        this app cannot snapshot {platform.host}, so save the three machines with your own tools, for example as{' '}
        <code>{name}</code>
      </>
    );
  }
  return (
    <>
      save one named <code>{name}</code> under Snapshots in <Link to="/guide/lab-setup">Lab setup</Link>
    </>
  );
}

/** Lab setup page: the same controls with the full output. */
export function LabPowerCard() {
  const lp = useLabPower();
  const [asking, setAsking] = useState(false);
  const { st, power } = lp;
  const usable = power !== 'unknown' && power !== 'unavailable';
  // Kept while there is output: a failed run is exactly when the log is needed.
  if (!lp.enabled || (!usable && !st.output)) return null;
  const busy = st.op !== null || !usable;
  return (
    <section className="card">
      <h2>Power</h2>
      <p className="muted">
        Start the three VMs before you practise and shut them down when you are done. Starting waits until{' '}
        {hasCluster ? 'every node is Ready' : 'cp1 answers'}
        {course.userBuildsCluster && (
          <>
            {' '}
            (before you have built the cluster, only until <code>cp1</code> answers)
          </>
        )}
        . Shutting down asks each VM to stop cleanly and only forces it off after two minutes. Only VMs named{' '}
        <code>cp1</code>, <code>w1</code> and <code>w2</code> of this lab are touched.
      </p>
      <div className="actions">
        <span className="small">
          Now:{' '}
          <span className={`status-pill ${st.op ? 'warn' : PILL[power].tone}`}>
            {st.op === 'on' ? 'starting' : st.op === 'off' ? 'shutting down' : PILL[power].text}
          </span>
        </span>
        <button type="button" className="primary" disabled={busy || power === 'on'} onClick={() => void lp.start()}>
          {st.op === 'on' ? 'Starting...' : 'Start lab'}
        </button>
        {asking ? (
          <>
            <button
              type="button"
              className="danger"
              onClick={() => {
                setAsking(false);
                void lp.stop();
              }}
            >
              Yes, shut down
            </button>
            <button type="button" onClick={() => setAsking(false)}>
              Cancel
            </button>
          </>
        ) : (
          <button type="button" disabled={busy || power === 'off'} onClick={() => setAsking(true)}>
            {st.op === 'off' ? 'Shutting down...' : 'Shut down lab'}
          </button>
        )}
      </div>
      <LabLog output={st.output} status={st.status} label="Output" onClear={clearPowerLog} />
    </section>
  );
}
