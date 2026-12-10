import { after, before, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createServer } from 'vite';
import { loadLabCourses } from '../scripts/courses.mjs';
import {
  buildSshArgs,
  computeLabHash,
  stripAnsi,
  validateExamLetter,
  validateHost,
  validateTaskId,
} from '../scripts/lab-bridge.mjs';

import {
  confLines,
  createScript,
  preflightScript,
  sshHint,
  validateProvisionConfig,
} from '../scripts/lab-provision.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

const goodLabConfig = {
  proxmoxHost: 'root@192.168.1.10',
  storage: 'local-lvm',
  bridge: 'vmbr0',
  gateway: '192.168.1.1',
  dns: '192.168.1.1',
  prefix: '24',
  ipCp1: '192.168.1.201',
  ipW1: '192.168.1.202',
  ipW2: '192.168.1.203',
  idTemplate: '9000',
  idCp1: '201',
  idW1: '202',
  idW2: '203',
};

// Every test runs once per course that has a lab: the core must behave the same whatever the course is called.
for (const course of loadLabCourses()) {
const TASK = readdirSync(course.tasksDir).find((id) => !course.isExamTask(id));
const X = course.examTaskPrefix;
const TAG = `${course.code}1`;
const DAYS = course.plan.days.length;

describe(`${course.id}: lab setup wizard backend`, () => {
  it('accepts the default settings', () => {
    const res = validateProvisionConfig(goodLabConfig, course);
    assert.equal(res.ok, true);
    assert.deepEqual(res.errors, {});
    assert.match(confLines(res.config), /^IP_CP1='192\.168\.1\.201'$/m);
    assert.match(confLines(res.config), /^ID_W2=203$/m);
  });

  it('rejects anything that could break out of a shell assignment', () => {
    const bad = {
      proxmoxHost: 'root@pve; reboot',
      storage: "local'; rm -rf /; '",
      bridge: 'vmbr0 $(id)',
      gateway: '192.168.1.1`id`',
      dns: '1.1.1.999',
      prefix: '24; id',
      ipCp1: '192.168.1.201\nreboot',
      ipW1: '$(id)',
      ipW2: '',
      idTemplate: '9000;id',
      idCp1: '-1',
      idW1: '20 2',
      idW2: '99',
    };
    const res = validateProvisionConfig(bad, course);
    assert.equal(res.ok, false);
    assert.deepEqual(Object.keys(res.errors).sort(), Object.keys(bad).sort());
    assert.equal(validateProvisionConfig(undefined, course).ok, false);
    assert.equal(validateProvisionConfig({ ...goodLabConfig, storage: { toString: () => 'x' } }).ok, false);
  });

  it('catches duplicate and off-network addresses and duplicate ids', () => {
    assert.ok(validateProvisionConfig({ ...goodLabConfig, ipW2: '192.168.1.202' }, course).errors.ipW2);
    assert.ok(validateProvisionConfig({ ...goodLabConfig, idW1: '201' }, course).errors.idW1);
    assert.ok(validateProvisionConfig({ ...goodLabConfig, ipW1: '192.168.2.202' }, course).errors.ipW1);
    assert.ok(validateProvisionConfig({ ...goodLabConfig, ipCp1: '192.168.1.1' }, course).errors.ipCp1);
    assert.ok(validateProvisionConfig({ ...goodLabConfig, ipCp1: '192.168.1.255' }, course).errors.ipCp1);
    assert.equal(validateProvisionConfig({ ...goodLabConfig, prefix: '16', ipW1: '192.168.2.202' }, course).ok, true);
  });

  it('builds remote scripts that keep uploaded files inside quoted heredocs', () => {
    const { config } = validateProvisionConfig(goodLabConfig, course);
    const script = createScript(config, {
      pubkey: 'ssh-ed25519 AAAA test@pc',
      createLab: '#!/usr/bin/env bash\r\necho "$HOME" `id`\r\n',
      snap: 'echo snap\n',
    });
    assert.ok(!script.includes('\r'));
    const tags = [...script.matchAll(/^cat > (\S+) <<'(LAB_EOF_[0-9a-f]{12})'$/gm)];
    assert.deepEqual(tags.map((m) => m[1]), ['my-pc.pub', 'lab.conf', 'create-lab.sh', 'snap.sh']);
    for (const [, , tag] of tags) assert.equal(script.split(`\n${tag}\n`).length, 2);
    assert.match(preflightScript(config), /^exit "\$fail"$/m);
  });

  it('explains the common ssh failures', () => {
    assert.match(sshHint('Permission denied (publickey,password).', 'root@10.0.0.5'), /authorized_keys/);
    assert.match(sshHint('WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!', 'ubuntu@10.0.0.9'), /ssh-keygen -R 10\.0\.0\.9/);
    assert.equal(sshHint('qm: something else', 'root@10.0.0.5'), '');
  });
});

describe(`${course.id}: lab-bridge helpers`, () => {
  it('validates SSH hosts strictly and blocks option/shell injection', () => {
    assert.equal(validateHost('ubuntu@192.168.1.201'), true);
    assert.equal(validateHost('cp1'), true);
    assert.equal(validateHost('admin_1@k8s-cp.local'), true);

    assert.equal(validateHost(''), false);
    assert.equal(validateHost('   '), false);
    assert.equal(validateHost('-oProxyCommand=id'), false);
    assert.equal(validateHost('ubuntu@-oProxyCommand=id'), false);
    assert.equal(validateHost('cp1; rm -rf /'), false);
    assert.equal(validateHost('cp1 && id'), false);
    assert.equal(validateHost('ubuntu@cp1 extra'), false);
  });

  it('validates task IDs and exam letters', () => {
    assert.equal(validateTaskId(course, TASK), true);
    assert.equal(validateTaskId(course, `${X}a-05`), true);
    assert.equal(validateTaskId(course, '../etc'), false);
    assert.equal(validateTaskId(course, 'does-not-exist'), false);

    assert.equal(validateExamLetter('a'), true);
    assert.equal(validateExamLetter('b'), true);
    assert.equal(validateExamLetter('c'), false);
    assert.equal(validateExamLetter('a;id'), false);
  });

  it('builds safe argv arrays for ssh without shell interpolation', () => {
    assert.deepEqual(buildSshArgs(course, { host: 'ubuntu@192.168.1.201', action: 'check', id: TASK, verbose: true }), [
      '-o',
      'BatchMode=yes',
      '-o',
      'ConnectTimeout=8',
      'ubuntu@192.168.1.201',
      'sudo',
      course.cmd,
      'check',
      '--details',
      '-v',
      TASK,
    ]);
    assert.deepEqual(buildSshArgs(course, { host: 'cp1', action: 'doctor' }), [
      '-o',
      'BatchMode=yes',
      '-o',
      'ConnectTimeout=8',
      'cp1',
      'sudo',
      course.cmd,
      'doctor',
    ]);
    assert.throws(() => buildSshArgs(course, { host: '-oProxyCommand=id', action: 'doctor' }));
    assert.throws(() => buildSshArgs(course, { host: 'cp1', action: 'evil' }));
  });

  it('computes a deterministic 12-char lab hash and strips ANSI codes', () => {
    const h1 = computeLabHash(course);
    const h2 = computeLabHash(course);
    assert.match(h1, /^[0-9a-f]{12}$/);
    assert.equal(h1, h2);
    assert.equal(stripAnsi('  \x1b[32mPASS\x1b[0m  ok\n'), '  PASS  ok\n');
  });
});

describe(`${course.id}: app core logic`, () => {
  let vite;
  let planMod;
  let scoringMod;
  let srsMod;
  let resultCodeMod;
  let contentMod;
  let powerMod;

  before(async () => {
    // Outside a browser the app takes its course from here (see src/course.ts).
    globalThis.__EXAM_PREP_COURSE__ = course.id;
    vite = await createServer({
      root,
      logLevel: 'silent',
      server: { middlewareMode: true },
      appType: 'custom',
    });
    planMod = await vite.ssrLoadModule('/src/lib/plan.ts');
    scoringMod = await vite.ssrLoadModule('/src/lib/scoring.ts');
    srsMod = await vite.ssrLoadModule('/src/lib/srs.ts');
    resultCodeMod = await vite.ssrLoadModule('/src/lib/resultCode.ts');
    contentMod = await vite.ssrLoadModule('/src/content/index.ts');
    powerMod = await vite.ssrLoadModule('/src/lib/labPower.ts');
  });

  after(async () => {
    await vite?.close();
  });

  it('reads lab power only from VMs the host vouches for', () => {
    const { derivePower } = powerMod;
    const vm = (status, id = '1') => ({ id, status, name: '', detail: '' });
    const lab = (cp1, w1, w2) => ({ reachable: true, vms: { template: vm('missing'), cp1: vm(cp1), w1: vm(w1), w2: vm(w2) } });
    assert.equal(derivePower(null).power, 'unknown');
    assert.equal(derivePower({ reachable: false, error: 'ssh: timed out' }).power, 'unavailable');
    assert.equal(derivePower(lab('running', 'running', 'running')).power, 'on');
    assert.equal(derivePower(lab('stopped', 'stopped', 'stopped')).power, 'off');
    assert.equal(derivePower(lab('running', 'stopped', 'busy')).power, 'partial');
    const wrong = derivePower(lab('running', 'missing', 'running'));
    assert.equal(wrong.power, 'unavailable');
    assert.match(wrong.reason, /^w1: there is no VM 1. Check the VM ids/);
  });

  it('generates unique review/cards IDs across all study plan lengths', () => {
    assert.equal(planMod.TEMPLATE_DAYS, DAYS);
    for (const days of [1, 10, 20, DAYS, 35, 45]) {
      const start = '2026-01-01';
      const endDate = new Date(new Date(start + 'T12:00:00').getTime() + (days - 1) * 86400000);
      const end = endDate.toISOString().slice(0, 10);
      const plan = planMod.buildPlan(start, end);
      assert.equal(plan.length, days);
      for (const day of plan) {
        const dayIds = day.items.map((i) => i.id);
        assert.equal(new Set(dayIds).size, dayIds.length, `Duplicate item IDs within day ${day.index} when span=${days}`);
      }
      const uniqueScopedIds = plan.flatMap((d) =>
        d.items.filter((i) => i.type === 'review' || i.type === 'cards').map((i) => i.id),
      );
      assert.equal(
        new Set(uniqueScopedIds).size,
        uniqueScopedIds.length,
        `Duplicate review/cards IDs across plan when span=${days}`,
      );
    }
    const full = planMod.buildPlan('2026-01-01', new Date(Date.UTC(2026, 0, DAYS)).toISOString().slice(0, 10));
    assert.equal(full.length, DAYS);
    const reviewIds = full.flatMap((d) => d.items.filter((i) => i.type === 'review').map((i) => i.id));
    assert.ok(reviewIds.includes('review-repair-exam-a'));
    assert.ok(reviewIds.includes('review-repair-exam-b'));
  });

  it('does not inflate scores for truncated bitstrings', () => {
    assert.equal(scoringMod.bitsRatio('11'), 1);
    assert.equal(scoringMod.bitsRatio('11', 4), 0.5);
    assert.equal(scoringMod.bitsRatio('', 4), 0);

    const examA = contentMod.examById('exam-a');
    assert.ok(examA);
    const partialResults = {};
    for (const t of examA.tasks) partialResults[t.id] = '1'; // truncated to 1 bit even for multi-check tasks
    const scored = scoringMod.scoreExam(examA, partialResults);
    assert.ok(scored.score < 50, `Expected truncated bits to score well below 50%, got ${scored.score}`);
  });

  it('spaces early SRS intervals cleanly and respects ease floor', () => {
    const today = '2026-12-07';
    const again = srsMod.review(undefined, 'again', today);
    const hard = srsMod.review(undefined, 'hard', today);
    const good = srsMod.review(undefined, 'good', today);
    const easy = srsMod.review(undefined, 'easy', today);

    assert.equal(again.interval, 0);
    assert.equal(hard.interval, 1);
    assert.equal(good.interval, 2);
    assert.equal(easy.interval, 4);
    assert.equal(srsMod.formatInterval(0), 'now');
    assert.equal(srsMod.formatInterval(2), '2d');

    let card = undefined;
    for (let i = 0; i < 10; i++) card = srsMod.review(card, 'again', today);
    assert.ok(card.ease >= 1.3);
  });

  it('parses task and exam result codes from noisy terminal output', () => {
    const noisyTask = `Checking ${TASK}\n  PASS  Node w2 is Ready\nPaste this line into the app:\n${TAG} ${TASK} 101\n`;
    assert.deepEqual(resultCodeMod.parseResultCode(noisyTask), {
      kind: 'task',
      id: TASK,
      bits: '101',
    });

    const examLine = `${TAG} exam-a ${X}a-01=11 ${X}a-02=101`;
    assert.deepEqual(resultCodeMod.parseResultCode(examLine), {
      kind: 'exam',
      id: 'exam-a',
      results: { [`${X}a-01`]: '11', [`${X}a-02`]: '101' },
    });

    assert.equal(resultCodeMod.parseResultCode('not a code'), null);
    assert.equal(resultCodeMod.parseResultCode(`${TAG} ${TASK} 102`), null);
    // A line tagged for another course is not this course's result.
    assert.equal(resultCodeMod.parseResultCode(`OTHER1 ${TASK} 101`), null);
  });
});
}
