import { resultTag } from '../course';

/**
 * Result codes printed by `<cmd> check` and `<cmd> check-exam`, tagged with the course's code:
 *   <CODE>1 <task> 101
 *   <CODE>1 exam-a <x>a-01=11 <x>a-02=010 ...
 * Each digit is one check: 1 passed, 0 failed.
 */
export type ParsedCode =
  | { kind: 'task'; id: string; bits: string }
  | { kind: 'exam'; id: string; results: Record<string, string> };

export function parseResultCode(text: string): ParsedCode | null {
  // The user may paste the whole terminal output: find the code line.
  // A single-line field flattens pasted newlines to spaces, so search inside lines too.
  const holder = text
    .split(/\r?\n/)
    .reverse()
    .find((l) => l.includes(`${resultTag} `));
  if (!holder) return null;
  const line = holder.slice(holder.lastIndexOf(`${resultTag} `)).trim();
  const parts = line.split(/\s+/).slice(1);
  if (parts.length < 2) return null;
  const [id, ...rest] = parts;
  if (rest.length === 1 && /^[01]+$/.test(rest[0])) return { kind: 'task', id, bits: rest[0] };
  const results: Record<string, string> = {};
  for (const part of rest) {
    const m = /^([a-z0-9-]+)=([01]+)$/.exec(part);
    if (!m) return null;
    results[m[1]] = m[2];
  }
  return Object.keys(results).length ? { kind: 'exam', id, results } : null;
}
