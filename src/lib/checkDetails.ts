// What a failed check found. `<cmd> check --details` prints one line per failed check:
//   <CODE>1D <task> <index> <exit> <late> <cmd> <output> <trace>
// with the last three base64-encoded ("-" when empty). The trace is bash's own record of the
// commands a `bash -c` check executed, with every value filled in, which is where "found" and
// "expected" come from. Nothing here is saved: details belong to the latest run only.
import { detailTag } from '../course';

export interface CheckDetail {
  exitCode: number;
  /** A check that waits for something failed, but passed when tried once more afterwards. */
  late: boolean;
  /** The check's command as written in check.sh. */
  cmd: string;
  output: string;
  trace: string;
}

/** Details of failed checks, by task id and then by the check's position. */
export type CheckDetails = Record<string, Record<number, CheckDetail>>;

// Not tied to line breaks: a single-line field flattens a pasted terminal output to spaces.
const DETAIL_LINE = new RegExp(
  `${detailTag} ([a-z0-9-]+) (\\d+) (\\d+) ([01]) ([A-Za-z0-9+/=-]+) ([A-Za-z0-9+/=-]+) ([A-Za-z0-9+/=-]+)`,
  'g',
);
const DETAIL_ROW = new RegExp(`^${detailTag} .*(\\r?\\n|$)`, 'gm');

function decode(b64: string): string {
  if (b64 === '-') return '';
  try {
    const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
    return new TextDecoder().decode(bytes);
  } catch {
    return '';
  }
}

export function parseCheckDetails(text: string): CheckDetails {
  const all: CheckDetails = {};
  for (const m of text.matchAll(DETAIL_LINE)) {
    (all[m[1]] ??= {})[Number(m[2])] = {
      exitCode: Number(m[3]),
      late: m[4] === '1',
      cmd: decode(m[5]),
      output: decode(m[6]).replace(/\s+$/, ''),
      trace: decode(m[7]),
    };
  }
  return all;
}

/** The raw log without the detail lines, which are for the app and unreadable to people. */
export function stripDetailLines(text: string): string {
  return text.replace(DETAIL_ROW, '');
}

/**
 * Splits a line of bash trace into words, undoing bash's quoting: '...', $'...' with escapes,
 * and backslashes. Returns null when the quoting does not close (a truncated trace).
 */
export function splitShellWords(text: string): string[] | null {
  const words: string[] = [];
  let cur = '';
  let has = false;
  let i = 0;
  const n = text.length;
  while (i < n) {
    const c = text[i];
    if (c === ' ' || c === '\t' || c === '\n') {
      if (has) words.push(cur);
      cur = '';
      has = false;
      i++;
    } else if (c === "'") {
      const end = text.indexOf("'", i + 1);
      if (end < 0) return null;
      cur += text.slice(i + 1, end);
      has = true;
      i = end + 1;
    } else if (c === '$' && text[i + 1] === "'") {
      i += 2;
      for (;;) {
        if (i >= n) return null;
        if (text[i] === "'") break;
        if (text[i] === '\\' && i + 1 < n) {
          const e = text[i + 1];
          cur += e === 'n' ? '\n' : e === 't' ? '\t' : e === 'r' ? '\r' : e === 'e' || e === 'E' ? '\x1b' : e;
          i += 2;
        } else {
          cur += text[i++];
        }
      }
      has = true;
      i++;
    } else if (c === '"') {
      const end = text.indexOf('"', i + 1);
      if (end < 0) return null;
      cur += text.slice(i + 1, end);
      has = true;
      i = end + 1;
    } else if (c === '\\' && i + 1 < n) {
      cur += text[i + 1];
      has = true;
      i += 2;
    } else {
      cur += c;
      has = true;
      i++;
    }
  }
  if (has) words.push(cur);
  return words;
}

/** The commands the check's own shell ran, in order (commands inside $(...) are left out). */
function topLevelSteps(trace: string): string[] {
  const steps: string[] = [];
  let open = false;
  for (const line of trace.split('\n')) {
    if (line.startsWith('+ ')) {
      steps.push(line.slice(2));
      open = true;
    } else if (/^\+{2,} /.test(line)) {
      open = false;
    } else if (open) {
      // A value spanning several lines continues the step above.
      steps[steps.length - 1] += `\n${line}`;
    }
  }
  return steps;
}

export interface CheckExplanation {
  /** Present only when the check's last step was a comparison that did not hold. */
  found?: string;
  expected?: string;
  /** The last command the check ran before it failed, when there is no comparison to show. */
  lastStep?: string;
  output: string;
  note?: string;
  exitCode: number;
  cmd: string;
}

const NUMERIC: Record<string, (a: number, b: number) => boolean> = {
  '-eq': (a, b) => a === b,
  '-ne': (a, b) => a !== b,
  '-gt': (a, b) => a > b,
  '-ge': (a, b) => a >= b,
  '-lt': (a, b) => a < b,
  '-le': (a, b) => a <= b,
};
const NUMERIC_WORDS: Record<string, string> = {
  '-eq': '',
  '-ne': 'anything but ',
  '-gt': 'more than ',
  '-ge': 'at least ',
  '-lt': 'less than ',
  '-le': 'at most ',
};

/** The words inside `[ ... ]`, `[[ ... ]]` or `test ...`, or null when the step is something else. */
function testWords(words: string[]): string[] | null {
  if (words[0] === '[' && words[words.length - 1] === ']') return words.slice(1, -1);
  if (words[0] === '[[' && words[words.length - 1] === ']]') return words.slice(1, -1);
  if (words[0] === 'test') return words.slice(1);
  return null;
}

/**
 * Reads a failed comparison as found against expected. Only claims this when the comparison,
 * with the values the trace shows, really is false: a check written as "must NOT equal" fails
 * when its comparison holds, and then there is no honest found/expected to give.
 */
function explainTest(t: string[], negated: boolean): { found: string; expected: string } | null {
  if (t.length === 3) {
    const [a, op, b] = t;
    if (op === '=' || op === '==') return a !== b ? { found: a, expected: b } : null;
    if (op === '!=') return a === b ? { found: a, expected: `anything but ${b}` } : null;
    if (op in NUMERIC) {
      const x = Number(a);
      const y = Number(b);
      if (a.trim() === '' || !Number.isFinite(x) || !Number.isFinite(y)) return { found: a, expected: `${NUMERIC_WORDS[op]}${b}` };
      return NUMERIC[op](x, y) ? null : { found: a, expected: `${NUMERIC_WORDS[op]}${b}` };
    }
    return null;
  }
  // File tests cannot be re-evaluated here, so they are only read when the check has no "!" in it.
  if (t.length === 2 && !negated) {
    const [op, v] = t;
    if (op === '-n') return v === '' ? { found: '', expected: 'a value, not empty' } : null;
    if (op === '-z') return v !== '' ? { found: v, expected: 'empty' } : null;
    if (op === '-f') return { found: `no file ${v}`, expected: `the file ${v} to exist` };
    if (op === '-d') return { found: `no directory ${v}`, expected: `the directory ${v} to exist` };
    if (op === '-e') return { found: `nothing at ${v}`, expected: `${v} to exist` };
    if (op === '-s') return { found: `${v} is missing or empty`, expected: `${v} to have content` };
    if (op === '-x') return { found: `${v} is missing or not executable`, expected: `${v} to be executable` };
    if (op === '-r') return { found: `${v} is missing or not readable`, expected: `${v} to be readable` };
  }
  return null;
}

const quoteWord = (w: string) => (w === '' ? "''" : /[\s'"$`\\|&;<>(){}*?!#~]/.test(w) ? `'${w.replace(/'/g, `'\\''`)}'` : w);

export function explainCheck(d: CheckDetail): CheckExplanation {
  const base: CheckExplanation = { output: d.output, exitCode: d.exitCode, cmd: d.cmd };
  if (d.late) {
    return {
      ...base,
      note: 'This passed when it was tried once more right after the check. Whatever it waits for was probably still starting: run the check again.',
    };
  }
  const negated = /(^|[\s;&|('"])!\s/.test(d.cmd);
  let words: string[] | null = null;
  if (d.trace.trim()) {
    const steps = topLevelSteps(d.trace);
    // "... || exit 1" ends on the exit; the step before it is the one that failed.
    while (steps.length > 1 && /^exit( \d+)?$/.test(steps[steps.length - 1].trim())) steps.pop();
    const last = steps[steps.length - 1];
    words = last ? splitShellWords(last) : null;
  } else {
    // A plain command (kubectl, test, ...) has no trace. Its words were joined with spaces, so
    // only the unambiguous case is read back.
    const plain = d.cmd.trim().split(/\s+/);
    if (plain[0] === 'test' && plain.length <= 4 && !/["'\\$]/.test(d.cmd)) words = plain;
  }
  if (!words || words.length === 0) return base;
  const t = testWords(words);
  const verdict = t ? explainTest(t, negated) : null;
  if (verdict) return { ...base, ...verdict };
  // Anything else (a grep at the end of a pipe, a "must not" check): say what ran, claim nothing.
  return d.trace.trim() ? { ...base, lastStep: words.map(quoteWord).join(' ') } : base;
}

// The exam review shows details only for the attempt they were collected with.
let examDetails: { at: string; details: CheckDetails } | null = null;
export function rememberExamDetails(at: string, details: CheckDetails) {
  examDetails = { at, details };
}
export function examDetailsFor(at: string): CheckDetails {
  return examDetails?.at === at ? examDetails.details : {};
}
