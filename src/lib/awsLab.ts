// The AWS lab, as the browser sees it: settings, the record of tasks with resources in the
// account, and the calls to the dev server, which runs the AWS CLI. No AWS keys pass through here.
import { labUrl } from '../course';
import { streamPost, type LabRunResult } from './labClient';
import { getProgress, update, type AwsLabSettings } from './store';

export const ACCOUNT_RE = /^\d{12}$/;
export const REGION_RE = /^[a-z]{2}(-[a-z]+)+-\d{1,2}$/;
export const PROFILE_RE = /^[A-Za-z0-9_.+=,@-]{0,64}$/;

/** Ready for tasks: the costs are accepted and an account is confirmed. */
export const awsReady = (s: AwsLabSettings | undefined) =>
  Boolean(s && s.costsAccepted && ACCOUNT_RE.test(s.account) && REGION_RE.test(s.region) && PROFILE_RE.test(s.profile));

export interface AwsIdentity {
  ok: boolean;
  error?: string;
  /** e.g. aws-cli/2.17.0 */
  cli?: string;
  account?: string;
  arn?: string;
  /** The profile signs in as the account's root user */
  root?: boolean;
  fields?: Record<string, string>;
}

/** Asks the dev server who the profile is. Changes nothing in AWS. */
export async function fetchAwsIdentity(profile: string, region: string): Promise<AwsIdentity> {
  try {
    const res = await fetch(labUrl('/__lab/aws/identity'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ aws: { profile, region } }),
    });
    return (await res.json()) as AwsIdentity;
  } catch (err) {
    return { ok: false, error: (err as Error)?.message || 'Could not reach the dev server.' };
  }
}

/** The profile name the sign-in uses when the user typed none. */
export const DEFAULT_LOGIN_PROFILE = 'examprep';

/**
 * Signs the profile in: the dev server starts the AWS CLI's sign-in, which opens the AWS sign-in
 * page in the browser of this PC. replace: the profile is signed in as somebody else, and the
 * user chose to replace that sign-in.
 */
export function runAwsLogin(
  profile: string,
  region: string,
  replace: boolean,
  onChunk: (t: string) => void,
  signal?: AbortSignal,
): Promise<LabRunResult> {
  return streamPost(labUrl('/__lab/aws/login'), { aws: { profile, region }, replace }, onChunk, signal);
}

/**
 * The sign-in page the AWS CLI printed, for a link in case the browser did not open by itself.
 * Only an https address at AWS counts, so that nothing else in the output becomes a link.
 */
export function signInUrl(output: string): string | null {
  for (const m of output.matchAll(/https:\/\/[^\s"'<>]+/g)) {
    try {
      const host = new URL(m[0]).hostname;
      if (/(^|\.)(aws\.amazon\.com|amazonaws\.com|awsapps\.com|signin\.aws)$/.test(host)) return m[0];
    } catch {
      // Not an address after all.
    }
  }
  return null;
}

/** The AWS CLI refused to replace the sign-in of a profile that is signed in as somebody else. */
export const loginNeedsReplace = (output: string) => /Press "Replace the sign-in"/.test(output);

/** The Regions the complete cleanup looks in: the lab Region and every one used before. */
export const labRegions = (s: AwsLabSettings) => [...new Set([s.region, ...s.regions])].filter((r) => REGION_RE.test(r));

export function runAwsScan(onChunk: (t: string) => void, signal?: AbortSignal): Promise<LabRunResult> {
  const aws = getProgress().settings.aws;
  return streamPost(labUrl('/__lab/aws/scan'), { aws, regions: labRegions(aws) }, onChunk, signal);
}

export function runAwsCleanup(includeBudget: boolean, onChunk: (t: string) => void, signal?: AbortSignal): Promise<LabRunResult> {
  const aws = getProgress().settings.aws;
  return streamPost(labUrl('/__lab/aws/cleanup'), { aws, regions: labRegions(aws), confirm: 'delete', includeBudget }, onChunk, signal);
}

export function runAwsBudget(email: string, limit: number, onChunk: (t: string) => void, signal?: AbortSignal): Promise<LabRunResult> {
  const aws = getProgress().settings.aws;
  return streamPost(labUrl('/__lab/aws/budget'), { aws, email, limit }, onChunk, signal);
}

export interface ScanItem {
  region: string;
  kind: string;
  label: string;
  id: string;
  name: string;
}

export interface ScanResult {
  found: ScanItem[];
  problems: { region: string; kind: string; label: string; error: string }[];
}

/** The scan the dev server put at the end of its output, or null. */
export function parseScan(text: string): ScanResult | null {
  const m = /EXAMPREP-SCAN ([A-Za-z0-9+/=]+)/.exec(text);
  if (!m) return null;
  try {
    const bytes = Uint8Array.from(atob(m[1]), (c) => c.charCodeAt(0));
    return JSON.parse(new TextDecoder().decode(bytes)) as ScanResult;
  } catch {
    return null;
  }
}

/** The scan's line is for the app; people read the list above it. */
export const stripScanLine = (text: string) => text.replace(/^EXAMPREP-SCAN .*(\r?\n|$)/gm, '');

// ---- Tasks with resources in the account ---------------------------------------------------

export function markLive(taskId: string) {
  update((d) => {
    const region = d.settings.aws.region;
    d.awsLive[taskId] = { at: new Date().toISOString(), region };
    if (!d.settings.aws.regions.includes(region)) d.settings.aws.regions.push(region);
  });
}

export function clearLive(taskId: string) {
  update((d) => {
    delete d.awsLive[taskId];
  });
}

/** After a complete cleanup that found nothing left. */
export function clearAllLive() {
  update((d) => {
    d.awsLive = {};
    d.settings.aws.regions = [];
  });
}

/** "3 hours", "2 days": how long ago, for the reminders. */
export function sinceText(iso: string, now = Date.now()) {
  const mins = Math.max(0, Math.round((now - Date.parse(iso)) / 60000));
  if (mins < 60) return `${mins} minute${mins === 1 ? '' : 's'}`;
  const hours = Math.round(mins / 60);
  if (hours < 48) return `${hours} hour${hours === 1 ? '' : 's'}`;
  const days = Math.round(hours / 24);
  return `${days} days`;
}
