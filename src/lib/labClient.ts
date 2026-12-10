import { useEffect, useState } from 'react';
import { hasAwsLab, labUrl, osUser } from '../course';
import { getProgress, useProgress, type LabSetupConfig } from './store';
import { awsReady } from './awsLab';

export type LabAction =
  | 'doctor'
  | 'hash'
  | 'setup'
  | 'check'
  | 'reset'
  | 'setup-exam'
  | 'check-exam'
  | 'reset-exam'
  | 'sync';

export type WizardStepId = 'check' | 'create' | 'verify' | 'connect';

export interface PlatformField {
  key: string;
  label: string;
  hint?: string;
  /** Value used until the user types another */
  def: string;
  advanced?: boolean;
  wide?: boolean;
  /** A fixed list to choose from instead of free text */
  options?: { value: string; label: string }[];
  /** Shown only while another field holds one of these values */
  showFor?: { key: string; values: string[] };
}

/** One place the lab VMs can live, as scripts/platforms/ describes it. */
export interface PlatformMeta {
  id: string;
  label: string;
  /** How to name what the app talks to, as in "the Proxmox host" */
  host: string;
  intro: string;
  fields: PlatformField[];
  advancedSummary?: string;
  fieldsHint?: string;
  /** Fields that must be filled before the host can be asked anything */
  required: string[];
  secret: { label: string; optional?: boolean } | null;
  /** Whether the dev server holds a password for it right now */
  hasSecret: boolean;
  /** Why this platform cannot create this course's VMs; empty when it can */
  blocked?: string;
  /** The same per system, for a course that offers a choice of systems */
  blockedByOs?: Record<string, string>;
  steps: WizardStepId[];
  caps: {
    create: boolean;
    destroy: boolean;
    power: boolean;
    snapshots: boolean;
    template: boolean;
    detached?: boolean;
    adopt?: boolean;
  };
}

export interface LabBridgeStatus {
  available: boolean;
  localHash?: string;
  /** File name of this PC's ssh public key, or null when there is none */
  publicKey?: string | null;
  platforms?: PlatformMeta[];
}

export interface LabRunRequest {
  host: string;
  action: LabAction;
  id?: string;
  verbose?: boolean;
}

export interface LabRunResult {
  ok: boolean;
  exitCode: number;
  stdout: string;
  stderr: string;
  localHash?: string;
  error?: string;
  /** Per-field validation messages from the lab setup wizard */
  fields?: Record<string, string>;
}

let cachedStatus: LabBridgeStatus | null = null;
let inflightStatus: Promise<LabBridgeStatus> | null = null;

export function checkBridgeStatus(): Promise<LabBridgeStatus> {
  if (cachedStatus) return Promise.resolve(cachedStatus);
  if (inflightStatus) return inflightStatus;
  inflightStatus = fetch(labUrl('/__lab/status'), { cache: 'no-store' })
    .then(async (res) => {
      if (!res.ok) return { available: false };
      const data = (await res.json()) as Partial<LabBridgeStatus>;
      return data.available
        ? { available: true, localHash: data.localHash, publicKey: data.publicKey, platforms: data.platforms }
        : { available: false };
    })
    .catch(() => ({ available: false }))
    .then((status) => {
      cachedStatus = status;
      inflightStatus = null;
      return status;
    });
  return inflightStatus;
}

const statusListeners = new Set<(s: LabBridgeStatus) => void>();

export function useLabBridge() {
  const p = useProgress();
  const [status, setStatus] = useState<LabBridgeStatus>(() => cachedStatus ?? { available: false });

  useEffect(() => {
    let active = true;
    checkBridgeStatus().then((s) => {
      if (active) setStatus(s);
    });
    statusListeners.add(setStatus);
    return () => {
      active = false;
      statusListeners.delete(setStatus);
    };
  }, []);

  // An AWS lab has no host: it is ready once the account is confirmed and the costs accepted.
  const host = hasAwsLab ? (awsReady(p.settings.aws) ? 'aws' : '') : p.settings.labHost.trim();
  return {
    available: status.available,
    localHash: status.localHash,
    publicKey: status.publicKey,
    platforms: status.platforms ?? [],
    host,
    configured: status.available && Boolean(host),
  };
}

/**
 * Hands a platform's password to the dev server, which keeps it in memory until it stops. It is
 * never stored in the browser. An empty password makes the dev server forget the one it has.
 */
export async function setLabSecret(platform: string, password: string): Promise<string | null> {
  try {
    const res = await fetch(labUrl('/__lab/secret'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ platform, password }),
    });
    const data = (await res.json()) as { ok?: boolean; error?: string; platforms?: PlatformMeta[] };
    if (!res.ok || !data.ok) return data.error || 'The dev server did not take the password.';
    if (cachedStatus && data.platforms) {
      cachedStatus = { ...cachedStatus, platforms: data.platforms };
      statusListeners.forEach((l) => l(cachedStatus!));
    }
    return null;
  } catch (err) {
    return (err as Error)?.message || 'Could not reach the dev server.';
  }
}

/**
 * The lab as the user set it up: the chosen platform, and its answers with defaults filled in for
 * every field the user has not touched. `ready` says whether there is enough to ask the host.
 */
export function useLab() {
  const p = useProgress();
  const bridge = useLabBridge();
  const stored = p.settings.labSetup;
  const platform = bridge.platforms.find((m) => m.id === (stored.platform || 'proxmox')) ?? null;
  const cfg: LabSetupConfig = { ...stored, platform: platform?.id ?? stored.platform ?? 'proxmox' };
  for (const f of platform?.fields ?? []) if (cfg[f.key] === undefined) cfg[f.key] = f.def;
  const ready =
    bridge.available &&
    platform !== null &&
    platform.required.every((k) => (cfg[k] ?? '').trim() !== '') &&
    (!platform.secret || platform.secret.optional === true || platform.hasSecret);
  return { bridge, platform, cfg, ready, labUser: labUserOf(platform, cfg), platforms: bridge.platforms };
}

/** The login on the lab nodes: the image's own (`ubuntu`, `rocky`) on VMs the app creates, the user's own on their own machines. */
export const labUserOf = (platform: PlatformMeta | null, cfg: LabSetupConfig) =>
  (platform?.fields.some((f) => f.key === 'labUser') && cfg.labUser?.trim()) || osUser;

export type ProvisionStep =
  | 'preflight'
  | 'create'
  | 'create-attach'
  | 'verify'
  | 'snapshot'
  | 'destroy'
  | 'snap-save'
  | 'snap-restore'
  | 'snap-delete'
  | 'power-on'
  | 'power-off';

export type LabVmKey = 'cp1' | 'w1' | 'w2';
export type RemoveTarget = LabVmKey | 'template';

/** Extra arguments some steps need; the server checks them again. */
export interface ProvisionExtras {
  targets?: RemoveTarget[];
  confirm?: string;
  name?: string;
}

export type LabVmStatus =
  | 'unknown'
  | 'missing'
  | 'foreign'
  | 'creating'
  | 'incomplete'
  | 'mismatch'
  | 'busy'
  | 'present'
  | 'running'
  | 'stopped';

export interface LabVm {
  id: string;
  status: LabVmStatus;
  name: string;
  detail: string;
}

export interface LabSnapshot {
  name: string;
  /** Unix seconds, 0 when unknown */
  time: number;
  on: LabVmKey[];
}

/** What the platform's host and cp1 report right now. Unknown facts are null/'unknown', never "absent". */
export interface LabState {
  reachable: boolean;
  error?: string;
  /** The platform needs a password the dev server does not hold */
  needsSecret?: boolean;
  fields?: Record<string, string>;
  host?: string;
  /** `template` only on platforms that keep one (a template VM or a base disk image) */
  vms?: Record<LabVmKey, LabVm> & { template?: LabVm };
  /** null when the host could not list them */
  snapshots?: LabSnapshot[] | null;
  create?: 'unknown' | 'none' | 'running' | 'interrupted' | 'ok' | 'failed';
  confMismatch?: boolean;
  /** Settings the lab on the host was created with, when it has one */
  hostConf?: Record<string, string> | null;
  /** null when cp1 is not running or could not be reached */
  nodes?: { w1: boolean | null; w2: boolean | null; cliInstalled: boolean | null; cliHash: string | null } | null;
  nodesError?: string;
  /** Exactly what the host printed, shown when something could not be understood */
  raw?: string;
  localHash?: string;
}

export async function fetchLabState(config: LabSetupConfig, signal?: AbortSignal): Promise<LabState> {
  try {
    const res = await fetch(labUrl('/__lab/state'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ config }),
      signal,
    });
    return (await res.json()) as LabState;
  } catch (err) {
    if ((err as Error)?.name === 'AbortError') throw err;
    return { reachable: false, error: (err as Error)?.message || 'Could not ask the dev server.' };
  }
}

export function runLabAction(
  req: LabRunRequest,
  onChunk?: (text: string) => void,
  signal?: AbortSignal,
): Promise<LabRunResult> {
  if (hasAwsLab) {
    const { action, id, verbose } = req;
    return streamPost(labUrl('/__lab/aws/run'), { action, id, verbose, aws: getProgress().settings.aws }, onChunk, signal);
  }
  return streamPost(labUrl('/__lab/run'), req, onChunk, signal);
}

export function runProvisionStep(
  step: ProvisionStep,
  config: LabSetupConfig,
  onChunk?: (text: string) => void,
  signal?: AbortSignal,
  extras?: ProvisionExtras,
): Promise<LabRunResult> {
  return streamPost(labUrl('/__lab/provision'), { step, config, ...extras }, onChunk, signal);
}

export async function streamPost(
  url: string,
  body: unknown,
  onChunk?: (text: string) => void,
  signal?: AbortSignal,
): Promise<LabRunResult> {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    signal,
  });

  if (!res.ok) {
    let msg = `Request failed (HTTP ${res.status})`;
    let fields: Record<string, string> | undefined;
    try {
      const data = (await res.json()) as { error?: string; fields?: Record<string, string> };
      if (data.error) msg = data.error;
      fields = data.fields;
    } catch {
      // Ignore parse error on non-JSON error body.
    }
    return { ok: false, exitCode: 1, stdout: '', stderr: msg, error: msg, fields };
  }

  const reader = res.body?.getReader();
  if (!reader) {
    return { ok: false, exitCode: 1, stdout: '', stderr: 'No response stream.', error: 'No response stream.' };
  }

  const decoder = new TextDecoder();
  let buffer = '';
  let finalResult: LabRunResult | null = null;
  let fallbackText = '';

  const processLine = (line: string) => {
    const trimmed = line.trim();
    if (!trimmed) return;
    try {
      const msg = JSON.parse(trimmed) as
        | { type: 'chunk'; stream: string; text: string }
        | { type: 'done'; ok: boolean; exitCode: number; stdout: string; stderr: string; localHash?: string };
      if (msg.type === 'chunk') {
        fallbackText += msg.text;
        onChunk?.(msg.text);
      } else if (msg.type === 'done') {
        finalResult = {
          ok: msg.ok,
          exitCode: msg.exitCode,
          stdout: msg.stdout,
          stderr: msg.stderr,
          localHash: msg.localHash,
        };
      }
    } catch {
      // Ignore malformed line.
    }
  };

  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    buffer += decoder.decode(value, { stream: true });
    let nl = buffer.indexOf('\n');
    while (nl >= 0) {
      processLine(buffer.slice(0, nl));
      buffer = buffer.slice(nl + 1);
      nl = buffer.indexOf('\n');
    }
  }
  buffer += decoder.decode();
  if (buffer.trim()) processLine(buffer);

  return (
    finalResult ?? {
      ok: false,
      exitCode: 1,
      stdout: fallbackText,
      stderr: 'Stream ended unexpectedly.',
      error: 'Stream ended unexpectedly.',
    }
  );
}
