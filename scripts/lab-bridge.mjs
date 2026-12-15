import { spawn } from 'node:child_process';
import { assembleLab, computeLabHash, listCourseIds, loadCourse, validateTaskId } from './courses.mjs';
import { findPublicKey, identityArgs, PROVISION_STEPS } from './lab-provision.mjs';
import { getLabState, platformsMeta, runLabStep, setSecret, validateLabConfig } from './platforms/index.mjs';
import { validateStepExtras } from './lab-ops.mjs';
import {
  createLab,
  makeAwsExec,
  runAwsTaskAction,
  validateAwsSettings,
  validateRegions,
  whoAmI,
} from './aws-lab.mjs';
import { cleanupAws, formatScan, putBudget, scanAws, scanLine, validEmail } from './aws-lab-cleanup.mjs';
import { runAwsLogin } from './aws-login.mjs';
import {
  closeAllTerminals,
  openTerminal,
  resizeTerminal,
  writeTerminal,
} from './lab-terminal.mjs';

const ALLOWED_ACTIONS = new Set([
  'doctor',
  'hash',
  'setup',
  'check',
  'reset',
  'setup-exam',
  'check-exam',
  'reset-exam',
  'sync',
]);

const MAX_BODY_BYTES = 16 * 1024;
const ANSI_RE = /\x1b\[[0-9;]*[A-Za-z]/g;

export function stripAnsi(text) {
  return String(text).replace(ANSI_RE, '');
}

export function validateHost(host) {
  if (typeof host !== 'string') return false;
  const h = host.trim();
  if (!h || h.length > 128) return false;
  if (h.startsWith('-') || h.includes('@-')) return false;
  return /^[a-zA-Z0-9._-]+(@[a-zA-Z0-9._-]+)?$/.test(h);
}

export function validateExamLetter(letter) {
  return letter === 'a' || letter === 'b';
}

export { computeLabHash, validateTaskId };

/** Copies the assembled lab folder of a course to cp1 and runs its install.sh there. */
export function syncLabToHost(course, rawHost, onChunk, signal) {
  const host = String(rawHost).trim();
  if (!validateHost(host)) {
    return Promise.reject(new Error('Invalid SSH host. Use user@host or an SSH host alias.'));
  }
  const labDir = assembleLab(course);
  const hash = computeLabHash(course);
  const dir = `~/${course.remoteLabDir}`;
  const remoteCmd = [
    `rm -rf ${dir}.tmp`,
    `mkdir -p ${dir}.tmp`,
    `tar -xf - -C ${dir}.tmp`,
    `rm -rf ${dir}`,
    `mv ${dir}.tmp ${dir}`,
    `printf '%s\\n' '${hash}' > ${dir}/.lab-hash`,
    `sudo bash ${dir}/install.sh`,
  ].join(' && ');

  return new Promise((resolvePromise) => {
    let stdout = '';
    let stderr = '';
    let settled = false;

    const tar = spawn('tar', ['--format=ustar', '-cf', '-', '-C', labDir, '.'], {
      shell: false,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    const ssh = spawn('ssh', [...identityArgs(course.sshKeys), '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8', host, remoteCmd], {
      shell: false,
      stdio: ['pipe', 'pipe', 'pipe'],
    });

    const timeout = setTimeout(() => {
      ssh.kill();
      tar.kill();
      stderr += '\nTimed out after 180s.';
      finish(124);
    }, 180_000);

    const onAbort = () => {
      ssh.kill();
      tar.kill();
      finish(130);
    };
    signal?.addEventListener('abort', onAbort, { once: true });

    const finish = (code) => {
      if (settled) return;
      settled = true;
      clearTimeout(timeout);
      signal?.removeEventListener('abort', onAbort);
      resolvePromise({ ok: code === 0, exitCode: code ?? 1, stdout, stderr, hash });
    };

    tar.stdout.on('data', (chunk) => {
      if (!ssh.stdin.destroyed) ssh.stdin.write(chunk);
    });
    tar.stdout.on('end', () => {
      if (!ssh.stdin.destroyed) ssh.stdin.end();
    });
    tar.stderr.on('data', (d) => {
      const text = d.toString();
      stderr += text;
      onChunk?.('stderr', text);
    });
    tar.on('error', (err) => {
      stderr += `tar error: ${err.message}\n`;
      onChunk?.('stderr', `tar error: ${err.message}\n`);
      ssh.kill();
      finish(1);
    });
    tar.on('close', (code) => {
      if (code && code !== 0) {
        const msg = `tar exited with code ${code}\n`;
        stderr += msg;
        onChunk?.('stderr', msg);
      }
    });

    ssh.stdout.on('data', (d) => {
      const text = d.toString();
      stdout += text;
      onChunk?.('stdout', text);
    });
    ssh.stderr.on('data', (d) => {
      const text = d.toString();
      stderr += text;
      onChunk?.('stderr', text);
    });
    ssh.on('error', (err) => {
      const msg = `ssh error: ${err.message}\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      tar.kill();
      finish(1);
    });
    ssh.on('close', (code) => {
      finish(code ?? 1);
    });
  });
}

export function buildSshArgs(course, { host, action, id, verbose }) {
  const cmd = course.cmd;
  if (!validateHost(host)) throw new Error('Invalid SSH host. Use user@host or an SSH host alias.');
  if (!ALLOWED_ACTIONS.has(action)) throw new Error(`Unsupported action: ${action}`);
  const h = host.trim();

  let remoteArgs;
  switch (action) {
    case 'hash':
      remoteArgs = [cmd, 'hash'];
      break;
    case 'doctor':
      remoteArgs = ['sudo', cmd, 'doctor'];
      break;
    case 'setup':
    case 'reset':
      if (!validateTaskId(course, id)) throw new Error(`Unknown task: ${id}`);
      remoteArgs = ['sudo', cmd, action, id];
      break;
    case 'check':
      if (!validateTaskId(course, id)) throw new Error(`Unknown task: ${id}`);
      remoteArgs = ['sudo', cmd, 'check', '--details', ...(verbose ? ['-v'] : []), id];
      break;
    case 'setup-exam':
    case 'reset-exam':
      if (!validateExamLetter(id)) throw new Error(`Exam must be "a" or "b", got "${id}"`);
      remoteArgs = ['sudo', cmd, action, id];
      break;
    case 'check-exam':
      if (!validateExamLetter(id)) throw new Error(`Exam must be "a" or "b", got "${id}"`);
      remoteArgs = ['sudo', cmd, 'check-exam', '--details', ...(verbose ? ['-v'] : []), id];
      break;
    default:
      throw new Error(`Unsupported action: ${action}`);
  }

  return ['-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8', h, ...remoteArgs];
}

export function runCliOnHost(course, opts, onChunk, signal) {
  if (opts?.action === 'sync') {
    return syncLabToHost(course, opts.host, onChunk, signal);
  }
  let args;
  try {
    args = buildSshArgs(course, opts);
  } catch (err) {
    return Promise.reject(err);
  }
  const timeoutMs = opts.action === 'setup-exam' || opts.action === 'reset-exam' ? 900_000 : 300_000;

  return new Promise((resolvePromise) => {
    let stdout = '';
    let stderr = '';
    let settled = false;

    const child = spawn('ssh', [...identityArgs(course.sshKeys), ...args], { shell: false, stdio: ['ignore', 'pipe', 'pipe'] });
    const timeout = setTimeout(() => {
      child.kill();
      const msg = `\nTimed out after ${Math.round(timeoutMs / 1000)}s.\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      finish(124);
    }, timeoutMs);

    const onAbort = () => {
      child.kill();
      finish(130);
    };
    signal?.addEventListener('abort', onAbort, { once: true });

    const finish = (code) => {
      if (settled) return;
      settled = true;
      clearTimeout(timeout);
      signal?.removeEventListener('abort', onAbort);
      resolvePromise({ ok: code === 0, exitCode: code ?? 1, stdout, stderr });
    };

    child.stdout.on('data', (d) => {
      const text = d.toString();
      stdout += text;
      onChunk?.('stdout', text);
    });
    child.stderr.on('data', (d) => {
      const text = d.toString();
      stderr += text;
      onChunk?.('stderr', text);
    });
    child.on('error', (err) => {
      const msg = `ssh error: ${err.message}\n`;
      stderr += msg;
      onChunk?.('stderr', msg);
      finish(1);
    });
    child.on('close', (code) => finish(code ?? 1));
  });
}

export function readJsonBody(req) {
  return new Promise((resolvePromise, reject) => {
    // A JSON content type cannot be sent cross-site without a CORS preflight, which keeps
    // other web pages from driving these endpoints.
    if (!/^application\/json\b/i.test(req.headers['content-type'] ?? '')) {
      reject(new Error('Content-Type must be application/json.'));
      return;
    }
    const chunks = [];
    let total = 0;
    req.on('data', (c) => {
      total += c.length;
      if (total > MAX_BODY_BYTES) {
        reject(new Error('Request body too large.'));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      try {
        const text = Buffer.concat(chunks).toString('utf8');
        resolvePromise(text ? JSON.parse(text) : {});
      } catch {
        reject(new Error('Invalid JSON body.'));
      }
    });
    req.on('error', (e) => reject(e));
  });
}

/**
 * The course a request is about: ?course=<id>, checked against the folders under courses/.
 * Throws when unknown, or when the course's lab is not of the kind the endpoint serves.
 */
export function courseOfRequest(req, root, kind = 'vm') {
  const id = new URL(req.url ?? '/', 'http://localhost').searchParams.get('course');
  const course = loadCourse(id, root);
  if (course.labKind === 'none') throw new Error(`Course ${course.id} has no lab.`);
  if (course.labKind !== kind) throw new Error(`Course ${course.id} has no ${kind === 'aws' ? 'AWS lab' : 'lab machines'}.`);
  return course;
}

/** Answers a POST with a stream of {type:'chunk'} lines and one {type:'done'} line, like /__lab/run. */
async function streamAnswer(res, work) {
  res.statusCode = 200;
  res.setHeader('Content-Type', 'application/x-ndjson');
  res.setHeader('Cache-Control', 'no-cache');
  const ac = new AbortController();
  res.on('close', () => {
    if (!res.writableEnded) ac.abort();
  });
  let stdout = '';
  const onChunk = (stream, text) => {
    if (stream !== 'stderr') stdout += text;
    if (!res.writableEnded) res.write(JSON.stringify({ type: 'chunk', stream, text: stripAnsi(text) }) + '\n');
  };
  let result;
  try {
    result = await work(onChunk, ac.signal);
  } catch (err) {
    onChunk('stderr', `${err.message}\n`);
    result = { ok: false, exitCode: ac.signal.aborted ? 130 : 1, stdout, stderr: err.message };
  }
  if (!res.writableEnded) {
    res.end(
      JSON.stringify({
        type: 'done',
        ok: result.ok,
        exitCode: result.exitCode,
        stdout: stripAnsi(result.stdout ?? stdout),
        stderr: stripAnsi(result.stderr ?? ''),
      }) + '\n',
    );
  }
}

/** The AWS endpoints: /__lab/aws/<what>. Every one runs the AWS CLI with the profile from the request. */
export function awsRoutes(server, root, json) {
  const parse = async (req, { requireAccount = true } = {}) => {
    const course = courseOfRequest(req, root, 'aws');
    const body = await readJsonBody(req);
    const checked = validateAwsSettings(body?.aws, { requireAccount });
    if (!checked.ok) {
      const e = new Error(Object.values(checked.errors)[0]);
      e.fields = checked.errors;
      throw e;
    }
    return { course, body, settings: checked.settings };
  };
  // What the user does before an account is confirmed: sign in, and ask who the profile is.
  const BEFORE_ACCOUNT = new Set(['/__lab/aws/identity', '/__lab/aws/login']);
  const route = (path, handler) =>
    server.middlewares.use(path, async (req, res, next) => {
      if (req.method !== 'POST') return next();
      let parsed;
      try {
        parsed = await parse(req, { requireAccount: !BEFORE_ACCOUNT.has(path) });
      } catch (err) {
        return json(res, 400, { ok: false, error: err.message, fields: err.fields });
      }
      return handler(req, res, parsed);
    });

  // Who the profile is, and which CLI. Changes nothing; this is how the user learns the account.
  route('/__lab/aws/identity', async (_req, res, { course, settings }) => {
    const exec = makeAwsExec();
    const version = await exec(['--version'], { timeoutMs: 20_000 });
    if (version.code !== 0) return json(res, 200, { ok: false, error: version.stderr.trim() || 'The AWS CLI did not run.' });
    const cli = (version.stdout || version.stderr).trim().split(/\s+/)[0] ?? '';
    try {
      const me = await whoAmI(createLab({ course, settings, exec }));
      json(res, 200, { ok: true, cli, ...me, root: /:root$/.test(me.arn) });
    } catch (err) {
      json(res, 200, { ok: false, cli, error: err.message });
    }
  });

  // Signs the profile in: the AWS CLI opens the AWS sign-in page in the browser of this PC.
  route('/__lab/aws/login', (_req, res, { body, settings }) =>
    streamAnswer(res, (onChunk, signal) =>
      runAwsLogin({ profile: settings.profile, region: settings.region, replace: Boolean(body?.replace) }, onChunk, { signal }),
    ),
  );

  route('/__lab/aws/run', (_req, res, { course, body, settings }) =>
    streamAnswer(res, (onChunk, signal) =>
      runAwsTaskAction(course, { action: body?.action, id: body?.id, verbose: Boolean(body?.verbose) }, settings, onChunk, { signal }),
    ),
  );

  route('/__lab/aws/scan', (_req, res, { course, body, settings }) =>
    streamAnswer(res, async (onChunk, signal) => {
      const regions = validateRegions(body?.regions, settings.region);
      const log = (t) => onChunk('stdout', t);
      log(`Looking for lab resources in ${regions.join(', ')} ...\n`);
      const scan = await scanAws(course, settings, regions, log, { signal });
      log(formatScan(scan));
      log(scanLine(scan));
      return { ok: true, exitCode: 0 };
    }),
  );

  route('/__lab/aws/cleanup', (_req, res, { course, body, settings }) => {
    if (body?.confirm !== 'delete') return json(res, 400, { ok: false, error: 'Type delete to confirm the cleanup.' });
    return streamAnswer(res, async (onChunk, signal) => {
      const regions = validateRegions(body?.regions, settings.region);
      const log = (t) => onChunk('stdout', t);
      // Both AWS courses use the same names, so one cleanup covers the tasks of all of them.
      const courses = [course, ...listCourseIds(root).map((id) => loadCourse(id, root)).filter((c) => c.hasAwsLab && c.id !== course.id)];
      const { scan, errors } = await cleanupAws(courses, settings, regions, log, { signal, includeBudget: Boolean(body?.includeBudget) });
      log(formatScan(scan));
      if (errors.length) log(`\n${errors.length} problem(s):\n  ${errors.join('\n  ')}\n`);
      log(scanLine(scan));
      const clean = scan.found.length === 0;
      log(clean ? '\nThe account holds nothing from the labs any more.\n' : '\nSome things are still there: see the list above.\n');
      return { ok: clean && errors.length === 0, exitCode: clean ? 0 : 1 };
    });
  });

  route('/__lab/aws/budget', (_req, res, { course, body, settings }) => {
    const email = String(body?.email ?? '').trim();
    const limit = Number(body?.limit);
    if (!validEmail(email)) return json(res, 400, { ok: false, error: 'Enter the e-mail address the alerts go to.' });
    if (!(limit >= 1 && limit <= 1000)) return json(res, 400, { ok: false, error: 'The monthly limit is between 1 and 1000 US dollars.' });
    return streamAnswer(res, async (onChunk, signal) => {
      await putBudget(course, settings, { email, limit }, (t) => onChunk('stdout', t), { signal });
      return { ok: true, exitCode: 0 };
    });
  });
}

export function labBridgePlugin(root = process.cwd()) {
  return {
    name: 'lab-bridge',
    apply: 'serve',
    configureServer(server) {
      // Shells must not outlive the dev server (a restart after editing these files included).
      server.httpServer?.on('close', closeAllTerminals);
      process.once('exit', closeAllTerminals);

      const json = (res, status, payload) => {
        res.statusCode = status;
        res.setHeader('Content-Type', 'application/json');
        res.setHeader('Cache-Control', 'no-store');
        res.end(JSON.stringify(payload));
      };

      awsRoutes(server, root, json);

      // Output of one terminal, streamed for as long as the page keeps the request open.
      server.middlewares.use('/__lab/term/open', async (req, res, next) => {
        if (req.method !== 'POST') return next();
        let body;
        try {
          body = await readJsonBody(req);
        } catch (err) {
          return json(res, 400, { error: err.message });
        }
        const send = (msg) => (res.writableEnded ? true : res.write(JSON.stringify(msg) + '\n'));
        let term;
        try {
          const course = courseOfRequest(req, root);
          term = openTerminal(
            { host: body?.host, cols: body?.cols, rows: body?.rows, keys: course.sshKeys },
            (buf) => {
              // A command that floods output must wait for the browser instead of filling memory.
              if (!send({ type: 'data', b64: buf.toString('base64') })) term?.pause();
            },
            (code, hint) => {
              send({ type: 'exit', code, hint });
              if (!res.writableEnded) res.end();
            },
          );
        } catch (err) {
          return json(res, 400, { error: err.message });
        }
        res.statusCode = 200;
        res.setHeader('Content-Type', 'application/x-ndjson');
        res.setHeader('Cache-Control', 'no-cache');
        res.on('drain', () => term.resume());
        res.on('close', () => term.kill());
        send({ type: 'open', id: term.id });
      });

      server.middlewares.use('/__lab/term/input', async (req, res, next) => {
        if (req.method !== 'POST') return next();
        try {
          const body = await readJsonBody(req);
          const ok =
            body?.resize === true
              ? resizeTerminal(body?.id, body?.cols, body?.rows)
              : writeTerminal(body?.id, body?.data);
          json(res, ok ? 200 : 404, { ok });
        } catch (err) {
          json(res, 400, { error: err.message });
        }
      });

      server.middlewares.use('/__lab/status', (req, res, next) => {
        if (req.method !== 'GET') return next();
        let course;
        try {
          course = loadCourse(new URL(req.url ?? '/', 'http://localhost').searchParams.get('course'), root);
          if (course.hasAwsLab) return json(res, 200, { available: true, kind: 'aws', platforms: [] });
          course = courseOfRequest(req, root);
        } catch (err) {
          return json(res, 400, { available: false, error: err.message });
        }
        json(res, 200, {
          available: true,
          localHash: computeLabHash(course),
          publicKey: findPublicKey(course.sshKeys)?.name ?? null,
          platforms: platformsMeta(course),
        });
      });

      // A password for a platform's host. Held by this process only; an empty one forgets it.
      server.middlewares.use('/__lab/secret', async (req, res, next) => {
        if (req.method !== 'POST') return next();
        try {
          const course = courseOfRequest(req, root);
          const body = await readJsonBody(req);
          setSecret(course, body?.platform, body?.password);
          json(res, 200, { ok: true, platforms: platformsMeta(course) });
        } catch (err) {
          json(res, 400, { ok: false, error: err.message });
        }
      });

      server.middlewares.use('/__lab/state', async (req, res, next) => {
        if (req.method !== 'POST') return next();
        res.setHeader('Content-Type', 'application/json');
        res.setHeader('Cache-Control', 'no-store');
        const ac = new AbortController();
        res.on('close', () => {
          if (!res.writableEnded) ac.abort();
        });
        try {
          const course = courseOfRequest(req, root);
          const body = await readJsonBody(req);
          const state = await getLabState(course, body?.config, ac.signal);
          res.statusCode = 200;
          res.end(JSON.stringify({ ...state, localHash: computeLabHash(course) }));
        } catch (err) {
          res.statusCode = 400;
          res.end(JSON.stringify({ reachable: false, error: err.message }));
        }
      });

      server.middlewares.use('/__lab/provision', async (req, res, next) => {
        if (req.method !== 'POST') return next();
        const sendError = (payload) => {
          res.statusCode = 400;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify(payload));
        };
        let body;
        let course;
        try {
          course = courseOfRequest(req, root);
          body = await readJsonBody(req);
        } catch (err) {
          return sendError({ error: err.message });
        }
        if (!PROVISION_STEPS.includes(body?.step)) return sendError({ error: `Unsupported step: ${body?.step}` });
        const checked = validateLabConfig(body?.config, course);
        if (!checked.ok) return sendError({ error: 'Some settings need fixing.', fields: checked.errors });
        const extras = { targets: body?.targets, confirm: body?.confirm, name: body?.name };
        const extrasError = validateStepExtras(body.step, extras);
        if (extrasError) return sendError({ error: extrasError });

        res.statusCode = 200;
        res.setHeader('Content-Type', 'application/x-ndjson');
        res.setHeader('Cache-Control', 'no-cache');
        const ac = new AbortController();
        res.on('close', () => {
          if (!res.writableEnded) ac.abort();
        });

        const onChunk = (stream, text) => {
          if (!res.writableEnded) {
            res.write(JSON.stringify({ type: 'chunk', stream, text: stripAnsi(text) }) + '\n');
          }
        };
        let result;
        try {
          result = await runLabStep(course, body.step, checked.config, onChunk, ac.signal, extras);
        } catch (err) {
          onChunk('stderr', err.message + '\n');
          result = { ok: false, exitCode: 1, stdout: '', stderr: err.message };
        }
        if (!res.writableEnded) {
          res.end(
            JSON.stringify({
              type: 'done',
              ok: result.ok,
              exitCode: result.exitCode,
              stdout: stripAnsi(result.stdout),
              stderr: stripAnsi(result.stderr),
            }) + '\n',
          );
        }
      });

      server.middlewares.use('/__lab/run', async (req, res, next) => {
        if (req.method !== 'POST') return next();
        let body;
        let course;
        try {
          course = courseOfRequest(req, root);
          body = await readJsonBody(req);
        } catch (err) {
          res.statusCode = 400;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify({ error: err.message }));
          return;
        }

        const opts = {
          host: body?.host,
          action: body?.action,
          id: body?.id,
          verbose: Boolean(body?.verbose),
        };

        try {
          if (opts.action === 'sync') {
            if (!validateHost(opts.host)) throw new Error('Invalid SSH host. Use user@host or an SSH host alias.');
          } else {
            buildSshArgs(course, opts);
          }
        } catch (err) {
          res.statusCode = 400;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify({ error: err.message }));
          return;
        }

        res.statusCode = 200;
        res.setHeader('Content-Type', 'application/x-ndjson');
        res.setHeader('Cache-Control', 'no-cache');

        const ac = new AbortController();
        res.on('close', () => {
          if (!res.writableEnded) ac.abort();
        });

        try {
          const result = await runCliOnHost(
            course,
            opts,
            (stream, text) => {
              if (!res.writableEnded) {
                res.write(JSON.stringify({ type: 'chunk', stream, text: stripAnsi(text) }) + '\n');
              }
            },
            ac.signal,
          );
          if (!res.writableEnded) {
            res.end(
              JSON.stringify({
                type: 'done',
                ok: result.ok,
                exitCode: result.exitCode,
                stdout: stripAnsi(result.stdout),
                stderr: stripAnsi(result.stderr),
                localHash: computeLabHash(course),
              }) + '\n',
            );
          }
        } catch (err) {
          if (!res.writableEnded) {
            res.end(
              JSON.stringify({
                type: 'done',
                ok: false,
                exitCode: 1,
                stdout: '',
                stderr: err.message,
                localHash: computeLabHash(course),
              }) + '\n',
            );
          }
        }
      });
    },
  };
}
