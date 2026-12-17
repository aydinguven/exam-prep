// AWS labs: tasks that run in the user's own AWS account through the AWS CLI v2 on this PC.
//
// The app never sees AWS keys. It runs `aws` with the profile the user chose in Lab setup, so the
// CLI's own configuration (IAM Identity Center, access keys, a role) decides who acts. Before
// anything is created, checked or deleted, the account the profile reaches is compared with the
// account the user confirmed in Lab setup; a mismatch stops the action.
//
// A task is a folder under courses/<id>/lab/tasks/<task>/ with task.md (as in the VM labs) and
// task.mjs, which exports:
//   setup(lab)   creates the starting point; must also work when an earlier attempt left things behind
//   reset(lab)   deletes everything the task and the user made for it; must not fail when nothing is there
//   checks       one async function per "## Checks" line of task.md, same order. A check passes when
//                it returns without throwing; lab.fail() and lab.expect() say what it found.
// Every name a task creates or asks for starts with "examprep-", which is how the complete cleanup
// finds what is left. Results are printed in the same format as the VM labs' `<cmd> check`.
import { spawn } from 'node:child_process';
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { labHelpers } from './aws-lab-helpers.mjs';

export const TAG_KEY = 'exam-prep-lab';
export const PREFIX = 'examprep';
export const BUDGET_NAME = 'examprep-lab-budget';
export const PROFILE_RE = /^[A-Za-z0-9_.+=,@-]{1,64}$/;
export const REGION_RE = /^[a-z]{2}(-[a-z]+)+-\d{1,2}$/;
export const ACCOUNT_RE = /^\d{12}$/;

/** Errors that mean "it is not there", which reset and cleanup treat as done. */
const NOT_FOUND_RE =
  /NoSuch[A-Za-z]*|NotFound|ResourceNotFoundException|does not exist|doesn't exist|NonExistentQueue|QueueDoesNotExist|cannot be found|could not be found|not found|InvalidGroup\.NotFound|InvalidVpcEndpointId|InvalidLaunchTemplateName\.NotFoundException|TrailNotFoundException|ValidationError: Stack .* does not exist/i;

export class AwsError extends Error {
  constructor(message, { exitCode = 1, stderr = '', command = '' } = {}) {
    super(message);
    this.name = 'AwsError';
    this.exitCode = exitCode;
    this.stderr = stderr;
    this.command = command;
    /** The error code AWS returned, e.g. NoSuchBucket */
    this.code = /An error occurred \(([A-Za-z0-9.]+)\)/.exec(stderr)?.[1] ?? '';
  }
  get notFound() {
    return NOT_FOUND_RE.test(this.code) || NOT_FOUND_RE.test(this.stderr);
  }
}

/** A check that did not pass, with what it found and, when it can say so, what it wanted. */
export class CheckFail extends Error {
  constructor(found, expected) {
    super(expected === undefined ? String(found) : `Found: ${found}\nExpected: ${expected}`);
    this.name = 'CheckFail';
    this.found = found;
    this.expected = expected;
  }
}

/**
 * Checks the AWS settings from the app. The profile may be empty (then the CLI's default
 * credentials are used); the region is required; the account is required for anything but
 * the identity check, which is how the user learns it.
 */
export function validateAwsSettings(raw, { requireAccount = true } = {}) {
  const profile = String(raw?.profile ?? '').trim();
  const region = String(raw?.region ?? '').trim();
  const account = String(raw?.account ?? '').trim();
  const errors = {};
  if (profile && !PROFILE_RE.test(profile)) errors.profile = 'A profile name has letters, digits and _ . + = , @ - only.';
  if (!REGION_RE.test(region)) errors.region = 'A Region looks like us-east-1 or eu-central-1.';
  if (requireAccount && !ACCOUNT_RE.test(account)) errors.account = 'Confirm the lab account in Lab setup first.';
  const ok = Object.keys(errors).length === 0;
  return { ok, errors, settings: { profile, region, account } };
}

export function validateRegions(list, fallback) {
  const regions = [...new Set([fallback, ...(Array.isArray(list) ? list : [])].map((r) => String(r ?? '').trim()))];
  return regions.filter((r) => REGION_RE.test(r)).slice(0, 20);
}

const quoteArg = (a) => (/^[A-Za-z0-9_./:=@,+-]+$/.test(a) ? a : `'${a.replace(/'/g, `'\\''`)}'`);

/**
 * Runs the AWS CLI: (args, { timeoutMs, onChunk, answer }) -> { code, stdout, stderr }. Tests pass their own.
 * onChunk(stream, text) gets the output while the command runs (the sign-in needs that).
 * answer: { when: RegExp, text } types text once, when the output so far matches: for the one
 * question of the sign-in that the user answered in the app before the command started.
 * AWS_ENDPOINT_URL in the environment of `npm start` points every call at an emulator instead.
 */
export function makeAwsExec({ env = process.env, signal } = {}) {
  return (args, { timeoutMs = 120_000, onChunk, answer } = {}) =>
    new Promise((resolvePromise) => {
      let stdout = '';
      let stderr = '';
      let settled = false;
      const child = spawn('aws', args, {
        shell: false,
        windowsHide: true,
        stdio: ['pipe', 'pipe', 'pipe'],
        env: { ...env, AWS_PAGER: '', AWS_CLI_AUTO_PROMPT: 'off' },
      });
      // Nobody types here, and a closed pipe says so on every system. The null device ('ignore')
      // does not: on Windows it counts as a terminal, so `aws login` asked for the profile's Region
      // after the browser step, in a console no one sees, and never wrote the profile.
      child.stdin.on('error', () => {});
      if (!answer) child.stdin.end();
      const finish = (code) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        signal?.removeEventListener('abort', onAbort);
        resolvePromise({ code, stdout, stderr });
      };
      const timer = setTimeout(() => {
        child.kill();
        stderr += `\nThe AWS CLI did not answer within ${Math.round(timeoutMs / 1000)}s.`;
        finish(124);
      }, timeoutMs);
      const onAbort = () => {
        child.kill();
        stderr += '\nStopped.';
        finish(130);
      };
      signal?.addEventListener('abort', onAbort, { once: true });
      let answered = false;
      const maybeAnswer = () => {
        if (!answer || answered || !answer.when.test(`${stdout}\n${stderr}`)) return;
        answered = true;
        child.stdin.end(answer.text);
      };
      child.stdout.on('data', (d) => {
        stdout += d.toString();
        onChunk?.('stdout', d.toString());
        maybeAnswer();
      });
      child.stderr.on('data', (d) => {
        stderr += d.toString();
        onChunk?.('stderr', d.toString());
        maybeAnswer();
      });
      child.on('error', (err) => {
        stderr +=
          err.code === 'ENOENT'
            ? 'The AWS CLI (aws) was not found. Install AWS CLI v2 and start the app again.'
            : `Could not run the AWS CLI: ${err.message}`;
        finish(127);
      });
      child.on('close', (code) => finish(code ?? 1));
    });
}

/** What the AWS CLI printed when it failed, made readable, with advice for the usual causes. */
export function explainCliError(stderr) {
  const text = String(stderr).trim();
  if (/Token has expired|refresh failed|SSO session|aws login|aws sso login|session has expired/i.test(text))
    return `${text}\nThe sign-in of this profile has expired. Press "Sign in to AWS" in Lab setup.`;
  if (/could not be found|config profile .* could not be found/i.test(text) && /profile/i.test(text))
    return `${text}\nThat profile is not in your AWS CLI configuration. Press "Sign in to AWS" in Lab setup to create it, or correct the name.`;
  if (/Unable to locate credentials|NoCredentialProviders/i.test(text))
    return `${text}\nThis profile has no credentials. Press "Sign in to AWS" in Lab setup.`;
  if (/AccessDenied|UnauthorizedOperation|not authorized/i.test(text))
    return `${text}\nThe identity of this profile lacks a permission the lab needs. Use an administrator in a lab account.`;
  return text;
}

/**
 * The lab object a task's functions get. Everything it does goes through the AWS CLI with the
 * user's profile and the lab Region.
 */
export function createLab({ course, task = null, settings, exec, log = () => {} }) {
  const { profile, region, account } = settings;
  const commands = [];

  const flatten = (args) =>
    args.flatMap((a) => (a === undefined || a === null || a === false ? [] : [typeof a === 'object' ? JSON.stringify(a) : String(a)]));

  async function raw(service, op, args, { regionOverride, timeoutMs } = {}) {
    const full = [service, op, ...flatten(args), '--output', 'json', '--region', regionOverride ?? region];
    if (profile) full.push('--profile', profile);
    const shown = `aws ${[service, op, ...flatten(args)].map(quoteArg).join(' ')}`;
    commands.push(shown);
    const res = await exec(full, { timeoutMs });
    if (res.code !== 0) throw new AwsError(explainCliError(res.stderr) || `aws ${service} ${op} failed`, { exitCode: res.code, stderr: res.stderr, command: shown });
    const out = res.stdout.trim();
    if (!out) return {};
    try {
      return JSON.parse(out);
    } catch {
      return { text: out };
    }
  }

  const lab = {
    course: course.id,
    task: task?.id ?? null,
    account,
    region,
    profile,
    prefix: PREFIX,
    tagKey: TAG_KEY,
    /** [{Key, Value}] for APIs that take a tag list */
    tags: [{ Key: TAG_KEY, Value: course.id }],
    /** Shorthand for --tags of most CLI commands */
    tagArg: `Key=${TAG_KEY},Value=${course.id}`,
    /** The commands run so far, for check details */
    commands,
    name: (suffix) => `${PREFIX}-${suffix}`,
    /** A bucket name that is unique to this account and Region */
    bucket: (suffix) => `${PREFIX}-${account}-${region}-${suffix}`,
    log: (text) => log(String(text).endsWith('\n') ? String(text) : `${text}\n`),

    /** Runs `aws <service> <op> <args...>` and returns its JSON. Objects in args are sent as JSON. */
    call: (service, op, ...args) => raw(service, op, args),
    /** The same in another Region (global services, buckets elsewhere). */
    callIn: (where, service, op, ...args) => raw(service, op, args, { regionOverride: where }),
    /** Like call, with a longer time limit for waiters and stack operations. */
    callLong: (service, op, ...args) => raw(service, op, args, { timeoutMs: 1_800_000 }),
    /** Like call, but null when the thing is not there. */
    async find(service, op, ...args) {
      try {
        return await raw(service, op, args);
      } catch (err) {
        if (err instanceof AwsError && err.notFound) return null;
        throw err;
      }
    },
    /** Runs a delete and treats "not there" as done. */
    async gone(service, op, ...args) {
      try {
        await raw(service, op, args);
        return true;
      } catch (err) {
        if (err instanceof AwsError && err.notFound) return false;
        throw err;
      }
    },
    /** Tries fn until it returns something truthy, or the time is up (eventual consistency, waits). */
    async retry(fn, { seconds = 60, every = 3 } = {}) {
      const until = Date.now() + seconds * 1000;
      let last;
      for (;;) {
        try {
          last = await fn();
          if (last) return last;
        } catch (err) {
          if (Date.now() >= until) throw err;
        }
        if (Date.now() >= until) return last;
        await new Promise((r) => setTimeout(r, every * 1000));
      }
    },

    // ---- Checks -------------------------------------------------------------------------
    fail(found, expected) {
      throw new CheckFail(found, expected);
    },
    /** Passes when actual equals expected (compared as JSON). */
    expect(actual, expected, what = '') {
      const a = JSON.stringify(actual ?? null);
      const e = JSON.stringify(expected ?? null);
      if (a !== e) throw new CheckFail(`${what ? what + ' ' : ''}${a}`, `${what ? what + ' ' : ''}${e}`);
    },
    /** Passes when cond is truthy; otherwise reports found/expected. */
    ok(cond, found, expected) {
      if (!cond) throw new CheckFail(found, expected);
    },

    // ---- CloudFormation, for the starting point of tasks that need a network -------------
    stackName: (suffix = task?.id) => `${PREFIX}-${suffix}`,
    async deployStack(templateFile = 'stack.yaml', params = {}, suffix = task?.id) {
      const name = lab.stackName(suffix);
      const file = join(task.dir, templateFile);
      lab.log(`Creating stack ${name} (this can take a few minutes) ...`);
      const overrides = Object.entries(params).map(([k, v]) => `${k}=${v}`);
      await raw(
        'cloudformation',
        'deploy',
        [
          '--stack-name',
          name,
          '--template-file',
          file,
          '--no-fail-on-empty-changeset',
          '--capabilities',
          'CAPABILITY_NAMED_IAM',
          '--tags',
          `${TAG_KEY}=${course.id}`,
          ...(overrides.length ? ['--parameter-overrides', ...overrides] : []),
        ],
        { timeoutMs: 1_800_000 },
      );
      return lab.stackOutputs(suffix);
    },
    async stackOutputs(suffix = task?.id) {
      const res = await lab.find('cloudformation', 'describe-stacks', '--stack-name', lab.stackName(suffix));
      const outs = res?.Stacks?.[0]?.Outputs ?? null;
      return outs ? Object.fromEntries(outs.map((o) => [o.OutputKey, o.OutputValue])) : null;
    },
    async deleteStack(suffix = task?.id) {
      const name = lab.stackName(suffix);
      if (!(await lab.find('cloudformation', 'describe-stacks', '--stack-name', name))) return false;
      lab.log(`Deleting stack ${name} ...`);
      await raw('cloudformation', 'delete-stack', ['--stack-name', name]);
      await raw('cloudformation', 'wait', ['stack-delete-complete', '--stack-name', name], { timeoutMs: 1_800_000 });
      return true;
    },
  };
  Object.assign(lab, labHelpers(lab));
  return lab;
}

// ---- Task modules ------------------------------------------------------------------------

export function awsTaskDir(course, id) {
  return join(course.tasksDir, id);
}

/** Loads a task's task.mjs. A changed file is loaded again, so editing a task needs no restart. */
export async function loadAwsTask(course, id) {
  if (typeof id !== 'string' || !/^[a-z0-9-]+$/.test(id)) throw new Error(`Unknown task: ${String(id).slice(0, 40)}`);
  const dir = awsTaskDir(course, id);
  const file = join(dir, 'task.mjs');
  if (!existsSync(join(dir, 'task.md')) || !existsSync(file)) throw new Error(`Unknown task: ${id}`);
  const mod = await import(`${pathToFileURL(file).href}?v=${statSync(file).mtimeMs}`);
  if (typeof mod.setup !== 'function' || typeof mod.reset !== 'function' || !Array.isArray(mod.checks))
    throw new Error(`tasks/${id}/task.mjs must export setup, reset and checks`);
  return { id, dir, module: mod, titles: checkTitlesOf(readFileSync(join(dir, 'task.md'), 'utf8')) };
}

export function listAwsTaskIds(course) {
  if (!existsSync(course.tasksDir)) return [];
  return readdirSync(course.tasksDir)
    .filter((d) => existsSync(join(course.tasksDir, d, 'task.mjs')))
    .sort();
}

const b64 = (text) => {
  const v = Buffer.from(String(text ?? ''), 'utf8').toString('base64');
  return v || '-';
};

/** Who the profile is: { account, arn, userId }. */
export async function whoAmI(lab) {
  const id = await lab.call('sts', 'get-caller-identity');
  return { account: String(id.Account ?? ''), arn: String(id.Arn ?? ''), userId: String(id.UserId ?? '') };
}

/** Stops with an explanation when the profile reaches another account than the confirmed one. */
export async function guardAccount(lab) {
  const me = await whoAmI(lab);
  if (me.account !== lab.account) {
    throw new Error(
      `The profile ${lab.profile || '(default)'} reaches account ${me.account}, but the lab is set up for account ${lab.account}. Nothing was changed. Check the profile in Lab setup.`,
    );
  }
  return me;
}

/**
 * Runs setup, check or reset of one task. Prints what it does through onChunk and returns
 * { ok, exitCode, stdout, stderr }. A check prints the result line the app records.
 */
export async function runAwsTaskAction(course, { action, id, verbose = false }, settings, onChunk = () => {}, { exec, signal } = {}) {
  let stdout = '';
  let stderr = '';
  const out = (text) => {
    stdout += text;
    onChunk('stdout', text);
  };
  const err = (text) => {
    stderr += text;
    onChunk('stderr', text);
  };
  const done = (ok, exitCode) => ({ ok, exitCode, stdout, stderr });
  try {
    if (!['setup', 'check', 'reset'].includes(action)) throw new Error(`Unsupported action: ${action}`);
    const task = await loadAwsTask(course, id);
    const lab = createLab({ course, task, settings, exec: exec ?? makeAwsExec({ signal }), log: out });
    await guardAccount(lab);
    const where = `account ${lab.account}, ${lab.region}`;
    if (action === 'setup') {
      out(`Setting up ${id} in ${where} ...\n`);
      await task.module.setup(lab);
      out('Ready. Read the task in the app and start your timer.\n');
      out('The resources of this task cost money while they exist: run Reset when you are done.\n');
      return done(true, 0);
    }
    if (action === 'reset') {
      out(`Deleting what ${id} created in ${where} ...\n`);
      await task.module.reset(lab);
      out(`Reset ${id} done.\n`);
      return done(true, 0);
    }
    out(`Checking ${id} in ${where}\n`);
    let bits = '';
    const detailLines = [];
    for (const [i, check] of task.module.checks.entries()) {
      lab.commands.length = 0;
      try {
        await check(lab);
        bits += '1';
        out(`  PASS  ${checkTitle(task, i)}\n`);
      } catch (e) {
        bits += '0';
        const message = e instanceof CheckFail || e instanceof AwsError ? e.message : `${e?.name ?? 'Error'}: ${e?.message ?? e}`;
        out(`  FAIL  ${checkTitle(task, i)}\n`);
        if (verbose) {
          for (const c of lab.commands) out(`        $ ${c}\n`);
          for (const line of message.split('\n').slice(0, 12)) out(`        | ${line}\n`);
        }
        detailLines.push(
          `${course.code}1D ${id} ${i} ${e instanceof AwsError ? e.exitCode || 1 : 1} 0 ${b64(lab.commands.join('\n').slice(0, 2000))} ${b64(message.slice(0, 3000))} -`,
        );
      }
    }
    for (const line of detailLines) out(`${line}\n`);
    out(`\nPaste this line into the app:\n${course.code}1 ${id} ${bits || '0'}\n`);
    return done(true, 0);
  } catch (e) {
    err(`${e?.message ?? e}\n`);
    return done(false, signal?.aborted ? 130 : 1);
  }
}

/** The check's line from task.md, for the PASS/FAIL output. Filled in by the bridge when it knows. */
function checkTitle(task, i) {
  return task.titles?.[i] ?? `Check ${i + 1}`;
}

/** The "## Checks" lines of a task.md, in order. */
export function checkTitlesOf(markdown) {
  const text = String(markdown).replace(/\r\n/g, '\n');
  const start = text.search(/^## Checks[ \t]*$/m);
  if (start < 0) return [];
  const rest = text.slice(start).split('\n').slice(1);
  const end = rest.findIndex((l) => /^## /.test(l));
  return (end < 0 ? rest : rest.slice(0, end))
    .filter((l) => /^\s*[-*] /.test(l))
    .map((l) => l.replace(/^\s*[-*] /, '').trim());
}
