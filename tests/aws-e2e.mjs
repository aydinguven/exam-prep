// End-to-end run of the AWS lab tasks against an AWS API emulator (moto), not a real account.
//
//   pip install "moto[server]"  &&  moto_server -p 5055
//   AWS_ENDPOINT_URL=http://127.0.0.1:5055 AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test npm run test:aws
//
// For every task with a solution below: setup, a check that must not pass, the solution, a check
// that must pass, reset, and a scan that must find nothing. Tasks whose services the emulator
// does not offer are listed as skipped. Needs the AWS CLI v2 on the PATH.
import assert from 'node:assert/strict';
import { loadAwsCourses } from '../scripts/courses.mjs';
import { createLab, listAwsTaskIds, loadAwsTask, makeAwsExec, runAwsTaskAction } from '../scripts/aws-lab.mjs';
import { cleanupAws, scanAws } from '../scripts/aws-lab-cleanup.mjs';
import { EMULATOR_GAPS, SOLUTIONS, SKIP } from './aws-solutions.mjs';

if (!process.env.AWS_ENDPOINT_URL) {
  console.error('Set AWS_ENDPOINT_URL to an emulator (moto_server). This test never runs against a real account.');
  process.exit(2);
}

const settings = { profile: '', region: process.env.AWS_REGION || 'us-east-1', account: process.env.LAB_ACCOUNT || '123456789012' };
const exec = makeAwsExec();
const only = process.argv.slice(2);
const quiet = () => {};
let failed = 0;

const bitsOf = (out) => /\b[A-Z]+1 \S+ ([01]+)\s*$/m.exec(out)?.[1] ?? '';
/** The bits with the checks the emulator cannot answer counted as passed. */
const solvedBits = (id, bits) => [...bits].map((b, i) => (EMULATOR_GAPS[id]?.[i] ? '1' : b)).join('');

for (const course of loadAwsCourses()) {
  for (const id of listAwsTaskIds(course)) {
    if (only.length && !only.includes(id)) continue;
    if (SKIP[id]) {
      console.log(`SKIP ${course.id} ${id}: ${SKIP[id]}`);
      continue;
    }
    const solve = SOLUTIONS[id];
    if (!solve) {
      console.log(`MISSING ${course.id} ${id}: no solution in tests/aws-solutions.mjs`);
      failed++;
      continue;
    }
    const log = [];
    const keep = (_s, t) => log.push(t);
    try {
      const setup = await runAwsTaskAction(course, { action: 'setup', id }, settings, keep, { exec });
      assert.ok(setup.ok, `setup failed:\n${setup.stderr}`);
      const before = await runAwsTaskAction(course, { action: 'check', id, verbose: true }, settings, keep, { exec });
      assert.ok(before.ok, `check failed to run:\n${before.stderr}`);
      assert.ok(bitsOf(before.stdout).includes('0'), `passes before it is solved: ${bitsOf(before.stdout)}`);
      const task = await loadAwsTask(course, id);
      await solve(createLab({ course, task, settings, exec, log: quiet }));
      const after = await runAwsTaskAction(course, { action: 'check', id, verbose: true }, settings, keep, { exec });
      assert.match(solvedBits(id, bitsOf(after.stdout)), /^1+$/, `does not pass after the solution:\n${after.stdout}`);
      // A second setup starts the task over: the checks fail again.
      const again = await runAwsTaskAction(course, { action: 'setup', id }, settings, keep, { exec });
      assert.ok(again.ok, `second setup failed:\n${again.stderr}`);
      const fresh = await runAwsTaskAction(course, { action: 'check', id }, settings, keep, { exec });
      assert.ok(bitsOf(fresh.stdout).includes('0'), `a new setup does not start over: ${bitsOf(fresh.stdout)}`);
      await solve(createLab({ course, task, settings, exec, log: quiet }));
      const reset = await runAwsTaskAction(course, { action: 'reset', id }, settings, keep, { exec });
      assert.ok(reset.ok, `reset failed:\n${reset.stderr}`);
      const scan = await scanAws(course, settings, [settings.region], quiet, { exec, includeBudget: false });
      assert.deepEqual(scan.found.map((f) => `${f.kind} ${f.name}`), [], 'reset left resources behind');
      const gaps = Object.keys(EMULATOR_GAPS[id] ?? {}).length;
      console.log(`PASS ${course.id} ${id} (${bitsOf(after.stdout).length} checks${gaps ? `, ${gaps} not answerable by the emulator` : ''})`);
    } catch (err) {
      failed++;
      console.log(`FAIL ${course.id} ${id}\n  ${String(err.message).split('\n').join('\n  ')}`);
      if (process.env.VERBOSE) console.log(log.join(''));
    }
  }
}

// The complete cleanup finds what a task left when its reset was never run.
if (!only.length) {
  try {
    const ids = [];
    for (const course of loadAwsCourses()) {
      for (const id of listAwsTaskIds(course).filter((t) => !SKIP[t] && SOLUTIONS[t])) {
        const setup = await runAwsTaskAction(course, { action: 'setup', id }, settings, quiet, { exec });
        assert.ok(setup.ok, `setup of ${id} failed:\n${setup.stderr}`);
        const task = await loadAwsTask(course, id);
        await SOLUTIONS[id](createLab({ course, task, settings, exec, log: quiet }));
        ids.push(id);
      }
    }
    const { scan, errors } = await cleanupAws(loadAwsCourses(), settings, [settings.region], quiet, { exec });
    // The reset of a task the emulator cannot run fails there for the same reason; that is not the cleanup's fault.
    const real = errors.filter((e) => !Object.keys(SKIP).some((id) => e.includes(` ${id}:`)));
    assert.deepEqual(scan.found.map((f) => `${f.kind} ${f.name}`), [], 'the cleanup left resources behind');
    assert.deepEqual(real, [], 'the cleanup reported errors');
    console.log(`PASS complete cleanup after ${ids.length} solved tasks`);
  } catch (err) {
    failed++;
    console.log(`FAIL complete cleanup\n  ${String(err.message).split('\n').join('\n  ')}`);
  }
}

if (failed) {
  console.log(`${failed} failed.`);
  process.exit(1);
}
console.log('All AWS lab tasks pass against the emulator.');
