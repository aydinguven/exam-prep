// Starting and shutting down the lab VMs on the platform's host. One state for the whole app, so the
// sidebar, task pages and Lab setup agree, and an operation keeps running when you change page.
import { useSyncExternalStore } from 'react';
import { fetchLabState, runProvisionStep, type LabState, type LabVmKey } from './labClient';
import type { LabSetupConfig } from './store';

export type PowerOp = 'on' | 'off';
export type Power = 'unknown' | 'unavailable' | 'on' | 'off' | 'partial';

export interface PowerState {
  lab: LabState | null;
  /** Date.now() of the last answer, 0 before the first */
  readAt: number;
  loading: boolean;
  op: PowerOp | null;
  output: string;
  status: 'idle' | 'running' | 'ok' | 'error';
}

const VM_KEYS: LabVmKey[] = ['cp1', 'w1', 'w2'];

let state: PowerState = { lab: null, readAt: 0, loading: false, op: null, output: '', status: 'idle' };
const listeners = new Set<() => void>();
const set = (patch: Partial<PowerState>) => {
  state = { ...state, ...patch };
  listeners.forEach((l) => l());
};
const subscribe = (l: () => void) => {
  listeners.add(l);
  return () => listeners.delete(l);
};

/** The current state outside React, for event handlers that must not see a stale copy. */
export const powerSnapshot = (): PowerState => state;

export function usePower(): PowerState {
  return useSyncExternalStore(subscribe, () => state);
}

/** What the host's answer means for power, and why when it cannot be used. */
export function derivePower(lab: LabState | null): { power: Power; reason: string } {
  if (!lab) return { power: 'unknown', reason: '' };
  if (!lab.reachable || !lab.vms) return { power: 'unavailable', reason: lab.error || 'The host did not answer.' };
  const vms = lab.vms;
  const odd = VM_KEYS.filter((k) => !['running', 'stopped', 'busy'].includes(vms[k].status));
  if (odd.length) {
    const k = odd[0];
    const why =
      vms[k].status === 'missing'
        ? `there is no VM ${vms[k].id}`
        : vms[k].detail || `its state is ${vms[k].status}`;
    return { power: 'unavailable', reason: `${k}: ${why}. Check the settings in Lab setup.` };
  }
  const up = VM_KEYS.filter((k) => vms[k].status !== 'stopped').length;
  return { power: up === 3 ? 'on' : up === 0 ? 'off' : 'partial', reason: '' };
}

let readAbort: AbortController | null = null;

/** The lab settings changed: what was read describes another host, so forget it. */
export function forgetPowerState() {
  readAbort?.abort();
  readAbort = null;
  set({ lab: null, readAt: 0, loading: false });
}

export async function refreshPower(config: LabSetupConfig): Promise<void> {
  readAbort?.abort();
  const ac = new AbortController();
  readAbort = ac;
  set({ loading: true });
  try {
    const lab = await fetchLabState(config, ac.signal);
    if (!ac.signal.aborted) set({ lab, readAt: Date.now() });
  } catch {
    // Aborted: a newer read is on its way.
  } finally {
    if (readAbort === ac) {
      readAbort = null;
      set({ loading: false });
    }
  }
}

/** Starts (and waits for the cluster) or shuts down the three VMs. Returns whether it worked. */
export async function runPower(config: LabSetupConfig, op: PowerOp): Promise<boolean> {
  if (state.op) return false;
  set({ op, output: '', status: 'running' });
  const append = (text: string) => set({ output: state.output + text });
  let ok = false;
  try {
    const res = await runProvisionStep(op === 'on' ? 'power-on' : 'power-off', config, append);
    ok = res.ok;
    if (!res.ok && res.error) append(res.error + '\n');
  } catch (err) {
    append(((err as Error)?.message || 'Could not ask the dev server.') + '\n');
  }
  set({ op: null, status: ok ? 'ok' : 'error' });
  void refreshPower(config);
  return ok;
}

export function clearPowerLog() {
  if (!state.op) set({ output: '', status: 'idle' });
}

/** The last line the running operation printed, for places too small for the whole log. */
export function lastLine(output: string): string {
  return (
    output
      .split(/\r?\n/)
      .map((l) => l.trim())
      .filter(Boolean)
      .pop() ?? ''
  );
}
