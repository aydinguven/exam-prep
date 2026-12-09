import { useCallback, useEffect, useRef, useState } from 'react';
import { stripDetailLines } from '../lib/checkDetails';
import { runLabAction, type LabAction, type LabRunResult } from '../lib/labClient';

export type LabLogStatus = 'idle' | 'running' | 'ok' | 'error';

export function useLabRunner(host: string) {
  const [output, setOutput] = useState('');
  const [status, setStatus] = useState<LabLogStatus>('idle');
  const [activeAction, setActiveAction] = useState<LabAction | null>(null);
  const abortRef = useRef<AbortController | null>(null);

  useEffect(() => () => abortRef.current?.abort(), []);

  const clear = useCallback(() => {
    setOutput('');
    setStatus('idle');
  }, []);

  const run = useCallback(
    async (action: LabAction, opts?: { id?: string; verbose?: boolean }): Promise<LabRunResult | null> => {
      if (!host || abortRef.current) return null;
      const ac = new AbortController();
      abortRef.current = ac;
      setActiveAction(action);
      setStatus('running');
      setOutput('');

      try {
        const res = await runLabAction(
          { host, action, id: opts?.id, verbose: opts?.verbose },
          (chunk) => setOutput((prev) => prev + chunk),
          ac.signal,
        );
        if (!res.ok && res.error) {
          setOutput((prev) => (prev ? `${prev}\n${res.error}` : res.error!));
        }
        setStatus(res.ok ? 'ok' : 'error');
        return res;
      } catch (err) {
        if ((err as Error)?.name !== 'AbortError') {
          const msg = (err as Error)?.message || 'Lab command failed.';
          setOutput((prev) => (prev ? `${prev}\n${msg}` : msg));
          setStatus('error');
        }
        return null;
      } finally {
        abortRef.current = null;
        setActiveAction(null);
      }
    },
    [host],
  );

  return { output, status, activeAction, busy: activeAction !== null, run, clear };
}

export function LabLog({
  output,
  status,
  label = 'Terminal output',
  open = true,
  onClear,
}: {
  output: string;
  status: LabLogStatus;
  label?: string;
  open?: boolean;
  onClear?: () => void;
}) {
  if (status === 'idle' && !output) return null;
  // Lines meant for the app (what each failed check found) are shown with the results instead.
  output = stripDetailLines(output);

  const badgeText = status === 'running' ? 'Running...' : status === 'ok' ? 'Done' : status === 'error' ? 'Failed' : '';
  const badgeTone = status === 'running' ? 'warn' : status === 'ok' ? 'good' : status === 'error' ? 'bad' : '';

  return (
    <details className="lab-log-wrap" open={open || status === 'running' || status === 'error'}>
      <summary className="small muted">
        <span>{label}</span>
        {badgeText && <span className={`status-pill ${badgeTone}`}>{badgeText}</span>}
      </summary>
      <pre className="lab-log">{output || (status === 'running' ? 'Connecting via SSH...\n' : '(no output)')}</pre>
      {onClear && status !== 'running' && (
        <div className="actions">
          <button type="button" onClick={onClear}>
            Clear output
          </button>
        </div>
      )}
    </details>
  );
}
