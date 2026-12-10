import { useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { cmd, course, hasAwsLab, hasLab, labNoun, osUser } from '../course';
import { awsReady } from '../lib/awsLab';
import { LabLog, useLabRunner } from '../components/LabRunner';
import { PageHeader } from '../components/ui';
import { useLabBridge } from '../lib/labClient';
import { exportProgress, importProgress, resetProgress, todayISO, update, useProgress } from '../lib/store';

/** The cp1 ssh target and the lab folder's sync state. Only for a course with a lab. */
function LabConnection() {
  const p = useProgress();
  const [remoteHash, setRemoteHash] = useState<string | null>(null);
  const bridge = useLabBridge();
  const runner = useLabRunner(bridge.host);

  const checkSync = async () => {
    const res = await runner.run('hash');
    if (res?.ok) {
      const h = res.stdout.trim().split(/\s+/).pop() ?? '';
      if (h) setRemoteHash(h);
    }
  };

  const syncLab = async () => {
    const res = await runner.run('sync');
    if (res?.ok && res.localHash) setRemoteHash(res.localHash);
  };

  const hashMatch =
    remoteHash && bridge.localHash ? remoteHash === bridge.localHash : null;

  return (
    <section className="card">
      <h2>Lab connection (optional)</h2>
      <p className="muted">
        Set your <code>cp1</code> SSH target to run <code>{cmd}</code> commands and sync <code>lab/</code> straight from
        task and exam pages. Requires passwordless SSH keys and passwordless <code>sudo</code> on <code>cp1</code>.
      </p>
      <div className="filters">
        <label>
          cp1 SSH host
          <input
            type="text"
            value={p.settings.labHost}
            placeholder={`${osUser}@${course.lab.ipCp1}`}
            onChange={(e) => {
              setRemoteHash(null);
              update((d) => void (d.settings.labHost = e.target.value));
            }}
          />
        </label>
      </div>
      {bridge.available ? (
        <>
          <div className="actions">
            <button type="button" disabled={!bridge.host || runner.busy} onClick={() => runner.run('doctor')}>
              {runner.activeAction === 'doctor' ? 'Checking...' : `Check ${labNoun} (${cmd} doctor)`}
            </button>
            <button type="button" disabled={!bridge.host || runner.busy} onClick={checkSync}>
              {runner.activeAction === 'hash' ? 'Checking...' : 'Check sync status'}
            </button>
            <button type="button" className="primary" disabled={!bridge.host || runner.busy} onClick={syncLab}>
              {runner.activeAction === 'sync' ? 'Syncing...' : 'Sync lab to cp1'}
            </button>
            {bridge.localHash && (
              <span className="muted small">
                Local: <code>{bridge.localHash}</code>
                {remoteHash && (
                  <>
                    {' · '}Remote: <code>{remoteHash}</code>{' '}
                    <span className={`status-pill ${hashMatch ? 'good' : 'warn'}`}>
                      {hashMatch ? 'In sync' : 'Out of sync'}
                    </span>
                  </>
                )}
              </span>
            )}
          </div>
          <LabLog output={runner.output} status={runner.status} onClear={runner.clear} />
        </>
      ) : (
        <p className="muted small">
          Direct SSH actions need the app's local server (<code>npm start</code>, <code>npm run serve</code> or the
          Windows package). Without it, copy commands from each task page as usual.
        </p>
      )}
    </section>
  );
}

export function SettingsPage() {
  const p = useProgress();
  const fileRef = useRef<HTMLInputElement>(null);
  const [message, setMessage] = useState('');

  const download = () => {
    const blob = new Blob([exportProgress()], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `${course.id}-progress-${todayISO()}.json`;
    a.click();
    URL.revokeObjectURL(a.href);
  };

  return (
    <>
      <PageHeader title="Settings" />
      <section className="card">
        <h2>Exam date</h2>
        <div className="filters">
          <label>
            Study start
            <input
              type="date"
              value={p.settings.startDate}
              onChange={(e) => e.target.value && update((d) => void (d.settings.startDate = e.target.value))}
            />
          </label>
          <label>
            Exam date
            <input
              type="date"
              value={p.settings.examDate}
              min={p.settings.startDate}
              onChange={(e) => update((d) => void (d.settings.examDate = e.target.value))}
            />
          </label>
        </div>
        <p className="muted small">The study plan is spread between these two dates.</p>
      </section>

      {hasLab && <LabConnection />}

      {hasAwsLab && (
        <section className="card">
          <h2>AWS lab</h2>
          {awsReady(p.settings.aws) ? (
            <p>
              Lab tasks run with the AWS CLI profile <code>{p.settings.aws.profile || 'default'}</code> in account{' '}
              <code>{p.settings.aws.account}</code>, Region <code>{p.settings.aws.region}</code>.
            </p>
          ) : (
            <p className="muted">The optional AWS lab tasks are not set up.</p>
          )}
          <p>
            <Link to="/guide/lab-setup">Open the AWS lab setup</Link>: costs, profile and account, budget alert, and the complete
            cleanup.
          </p>
        </section>
      )}

      <section className="card">
        <h2>Progress</h2>
        <p className="muted">
          Progress is stored in this browser only. Export a copy now and then, or to move to another browser.
        </p>
        <div className="actions">
          <button type="button" onClick={download}>
            Export to file
          </button>
          <button type="button" onClick={() => fileRef.current?.click()}>
            Import from file
          </button>
          <input
            ref={fileRef}
            type="file"
            accept="application/json"
            hidden
            onChange={async (e) => {
              const file = e.target.files?.[0];
              if (!file) return;
              setMessage(importProgress(await file.text()) ? 'Progress imported.' : `That file is not a ${course.name} export.`);
              e.target.value = '';
            }}
          />
          <span className="spacer" />
          <button
            type="button"
            className="danger"
            onClick={() => {
              if (confirm('Delete all progress in this browser? This cannot be undone.')) {
                resetProgress();
                setMessage('Progress deleted.');
              }
            }}
          >
            Delete all progress
          </button>
        </div>
        {message && <p>{message}</p>}
      </section>
    </>
  );
}
