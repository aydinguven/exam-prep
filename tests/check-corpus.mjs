// Runs every lab check script of every course with and without details against stand-in commands
// (needs bash, takes a few minutes), then reports how many failed checks the app can explain and how.
//   npm run test:checks                     every course, all three modes
//   npm run test:checks -- <course> mix     one course, one mode: ok | fail | mix
// Tasks run in shards side by side (LAB_SHARDS, default: CPU count / modes), because starting a
// process is slow on Windows and one serial pass would take an hour.
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';
import { join } from 'node:path';
import { createServer } from 'vite';
import { assembleLab, coursesFromArgs, listCourseIds, ROOT as root } from '../scripts/courses.mjs';

// On Windows, bash is usually Git Bash and often not on PATH outside a Git Bash shell.
const bash =
  process.platform !== 'win32'
    ? 'bash'
    : ([
        process.env.LAB_BASH,
        join(process.env.ProgramFiles ?? 'C:\\Program Files', 'Git', 'bin', 'bash.exe'),
        join(process.env.LOCALAPPDATA ?? '', 'Programs', 'Git', 'bin', 'bash.exe'),
      ].find((p) => p && existsSync(p)) ?? 'bash');
const args = process.argv.slice(2);
const courses = coursesFromArgs(args).filter((c) => c.hasLab);
const named = args.filter((a) => !listCourseIds().includes(a));
const modes = named.length ? named : ['ok', 'fail', 'mix'];
const shards = Math.max(1, Number(process.env.LAB_SHARDS) || Math.floor(availableParallelism() / modes.length));
const work = mkdtempSync(join(tmpdir(), 'lab-checks-'));
let failed = false;

function runShard(course, lab, mode, k) {
  const out = join(work, `${course.id}-${mode}-${k}.txt`).replace(/\\/g, '/');
  return new Promise((resolve) => {
    let stdout = '';
    let stderr = '';
    const child = spawn(bash, ['tests/check-corpus.sh', lab, `${course.code}1D`, mode, out, `${k}/${shards}`], { cwd: root });
    child.stdout.on('data', (d) => (stdout += d));
    child.stderr.on('data', (d) => (stderr += d));
    child.on('error', (error) => resolve({ out, status: null, stdout, stderr, error }));
    child.on('close', (status) => resolve({ out, status, stdout, stderr }));
  });
}

async function runCourse(course) {
  // The checks run against the assembled lab folder, the one that goes to cp1.
  const lab = assembleLab(course, join(work, `lab-${course.id}`)).replace(/\\/g, '/');
  // Outside a browser the app takes its course from here (see src/course.ts).
  globalThis.__EXAM_PREP_COURSE__ = course.id;
  const vite = await createServer({ root, logLevel: 'silent', server: { middlewareMode: true }, appType: 'custom' });
  try {
    const { parseCheckDetails, explainCheck } = await vite.ssrLoadModule('/src/lib/checkDetails.ts');
    const runs = await Promise.all(
      modes.map((mode) => Promise.all(Array.from({ length: shards }, (_, k) => runShard(course, lab, mode, k)))),
    );
    modes.forEach((mode, i) => {
      const tag = `[${course.id} ${mode}]`;
      let tasks = 0;
      let checks = 0;
      let failedChecks = 0;
      let details = '';
      let modeFailed = false;
      for (const res of runs[i]) {
        const summary = res.stdout.trim();
        if (res.status !== 0) {
          modeFailed = true;
          const why = res.error ? ` (${res.error.message}; set LAB_BASH to bash.exe)` : '';
          console.log(`${tag} FAILED${why}\n${summary}\n${res.stderr}`);
          continue;
        }
        const [, t, c, f] = summary.split(' ');
        tasks += Number(t);
        checks += Number(c);
        failedChecks += Number(f);
        details += readFileSync(res.out, 'utf8');
      }
      if (modeFailed) {
        failed = true;
        return;
      }
      const count = { compared: 0, step: 0, output: 0, late: 0, bare: 0 };
      let records = 0;
      for (const perTask of Object.values(parseCheckDetails(details))) {
        for (const d of Object.values(perTask)) {
          records++;
          const e = explainCheck(d);
          if (e.note) count.late++;
          else if (e.found !== undefined) count.compared++;
          else if (e.lastStep) count.step++;
          else if (e.output) count.output++;
          else count.bare++;
        }
      }
      if (records !== failedChecks) {
        failed = true;
        console.log(`${tag} FAILED: ${failedChecks} failed checks but ${records} readable records`);
      }
      console.log(
        `${tag} ${tasks} tasks, ${checks} checks, same results with and without details. ` +
          `${failedChecks} failed: ${count.compared} found/expected, ${count.step} stopping step, ` +
          `${count.output} output only, ${count.late} passed on the extra try, ${count.bare} exit code only.`,
      );
    });
  } finally {
    await vite.close();
  }
}

try {
  for (const course of courses) await runCourse(course);
} finally {
  rmSync(work, { recursive: true, force: true });
}
process.exit(failed ? 1 : 0);
