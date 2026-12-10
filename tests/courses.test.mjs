// Courses share one app and may share one lab cluster. These tests pin down what keeps them
// apart (names on cp1 and on the Proxmox host, VM ids, task id prefixes, ssh keys) and that the
// core itself belongs to no course.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { assembleLab, computeLabHash, loadCourse, loadCourses, loadLabCourses, renderCoreLab, ROOT } from '../scripts/courses.mjs';
import { courseOfRequest } from '../scripts/lab-bridge.mjs';
import { nodeStateScript, parseNodeState } from '../scripts/lab-ops.mjs';
import { findPublicKey, identityArgs } from '../scripts/lab-provision.mjs';
import { spawnSync } from 'node:child_process';

// Names on cp1, VM ids and ssh keys exist only for courses with a lab.
const courses = loadLabCourses();
const everyCourse = loadCourses();
const hasBash = spawnSync('bash', ['-c', 'command -v sha256sum >/dev/null && echo ok'], { encoding: 'utf8' }).stdout?.trim() === 'ok';

/** Every file under dir (relative paths), skipping the named folders. */
function files(dir, skip = []) {
  const out = [];
  const walk = (rel) => {
    for (const name of readdirSync(join(dir, rel))) {
      const r = rel ? `${rel}/${name}` : name;
      if (skip.includes(name)) continue;
      if (statSync(join(dir, r)).isDirectory()) walk(r);
      else out.push(r);
    }
  };
  walk('');
  return out;
}

describe('the core belongs to no course', () => {
  it('names no course in src, scripts, lab or tests', () => {
    // A course's command or code as a whole word, in any case: abc, ABC1, "abc-lab", /opt/abc.
    const names = everyCourse.flatMap((c) => [c.id, c.cmd]).filter(Boolean).map((n) => n.replace(/[^a-z0-9]/g, ''));
    const re = new RegExp(`(^|[^a-z0-9])(${[...new Set(names)].join('|')})(1d?)?([^a-z0-9]|$)`, 'i');
    for (const dir of ['src', 'scripts', 'lab', 'tests']) {
      for (const f of files(join(ROOT, dir))) {
        const text = readFileSync(join(ROOT, dir, f), 'utf8');
        const line = text.split('\n').find((l) => re.test(l));
        assert.equal(line, undefined, `${dir}/${f} names a course: ${line?.trim().slice(0, 100)}`);
      }
    }
  });

  it('refuses a course id that is not a folder under courses/', () => {
    for (const bad of ['', '..', '../x', 'nope', 'NOPE', 'a/b', undefined, null, 42]) {
      assert.throws(() => loadCourse(bad), /Unknown course/, String(bad));
    }
    assert.throws(() => courseOfRequest({ url: '/?course=..%2F..' }, ROOT), /Unknown course/);
    assert.throws(() => courseOfRequest({ url: '/' }, ROOT), /Unknown course/);
    assert.equal(courseOfRequest({ url: `/?course=${courses[0].id}` }, ROOT).id, courses[0].id);
    // The dev server only talks to lab machines: a course without a lab gets no answer from it.
    for (const c of everyCourse.filter((x) => !x.hasLab)) {
      assert.throws(() => courseOfRequest({ url: `/?course=${c.id}` }, ROOT), /has no lab/);
    }
  });
});

describe('courses stay apart on a shared lab', () => {
  const unique = (label, value) => {
    const seen = new Map();
    for (const c of courses) {
      for (const v of [value(c)].flat()) {
        assert.equal(seen.has(v), false, `${label} ${v} is used by ${seen.get(v)} and ${c.id}`);
        seen.set(v, c.id);
      }
    }
  };

  it('gives every course its own names on cp1 and on the Proxmox host', () => {
    unique('command', (c) => c.cmd);
    unique('result code', (c) => c.code);
    unique('lab folder', (c) => c.remoteLabDir);
    unique('Proxmox folder', (c) => c.pveDir);
    unique('template name', (c) => c.templateName);
  });

  it('defaults to VM ids and addresses no other course uses', () => {
    unique('VM id', (c) => [c.lab.idTemplate, c.lab.idCp1, c.lab.idW1, c.lab.idW2]);
    unique('address', (c) => [c.lab.ipCp1, c.lab.ipW1, c.lab.ipW2]);
    for (const c of courses) {
      const lab = renderCoreLab(c);
      assert.match(lab.get('proxmox/snap.sh'), new RegExp(`^VMS="${c.lab.idCp1} ${c.lab.idW1} ${c.lab.idW2}"$`, 'm'));
      assert.match(lab.get('proxmox/create-lab.sh'), new RegExp(`^ID_TEMPLATE=${c.lab.idTemplate}\\b`, 'm'));
    }
  });

  it('keeps task ids, which are also namespaces, clear of every other course', () => {
    const prefixes = (c) => [...new Set(c.domains.flatMap((d) => d.competencies.map((k) => k.id.split('-')[0])))];
    unique('task id prefix', (c) => [...prefixes(c), `${c.examTaskPrefix}a`, `${c.examTaskPrefix}b`]);
    for (const c of courses) {
      const own = new RegExp(`^(${prefixes(c).join('|')})-[a-z]+(-[a-z]+)*-\\d\\d$|^${c.examTaskPrefix}[ab]-\\d\\d$`);
      for (const id of readdirSync(c.tasksDir)) assert.match(id, own, `${c.id}: ${id}`);
    }
  });

  it('never uses another course\'s names in the scripts that run on the lab', () => {
    for (const c of courses) {
      const dir = assembleLab(c, mkdtempSync(join(tmpdir(), `lab-${c.id}-`)));
      try {
        for (const o of courses.filter((x) => x.id !== c.id)) {
          // ~/lab, /root/<cmd>-lab, /etc/<cmd>-lab.conf, /opt/<cmd>, /usr/local/bin/<cmd>, <cmd>_known_hosts
          const theirs = new RegExp(
            `~/${o.remoteLabDir}(?![\\w-])|${o.pveDir}(?![\\w])|/etc/${o.cmd}-lab\\.conf|/opt/${o.cmd}(?![\\w])|/usr/local/bin/${o.cmd}(?![\\w])|(?<![\\w])${o.cmd}_known_hosts|(?<![\\w])${o.templateName}`,
          );
          for (const f of files(dir, ['tasks']).filter((x) => !x.endsWith('.md'))) {
            const hit = theirs.exec(readFileSync(join(dir, f), 'utf8'));
            assert.equal(hit, null, `${c.id} lab/${f} contains "${hit?.[0]}" of ${o.id}`);
          }
        }
      } finally {
        rmSync(dir, { recursive: true, force: true });
      }
    }
  });

  it('uses a lab-only ssh key in the order the course lists them', () => {
    const home = mkdtempSync(join(tmpdir(), 'lab-home-'));
    try {
      mkdirSync(join(home, '.ssh'));
      for (const c of courses) assert.deepEqual(identityArgs(c.sshKeys, home), []);
      const shared = courses.find((c) => c.sshKeys.length > 1);
      const keys = shared?.sshKeys ?? ['own_lab', 'other_lab'];
      const [own, other] = keys;
      writeFileSync(join(home, '.ssh', other), 'key');
      writeFileSync(join(home, '.ssh', `${other}.pub`), 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA other-lab\n');
      assert.deepEqual(identityArgs(keys, home), ['-i', join(home, '.ssh', other), '-o', 'IdentitiesOnly=yes']);
      assert.equal(findPublicKey(keys, home)?.name, `${other}.pub`);
      writeFileSync(join(home, '.ssh', own), 'key');
      writeFileSync(join(home, '.ssh', `${own}.pub`), 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB own-lab\n');
      assert.deepEqual(identityArgs(keys, home), ['-i', join(home, '.ssh', own), '-o', 'IdentitiesOnly=yes']);
      assert.equal(findPublicKey(keys, home)?.name, `${own}.pub`);
    } finally {
      rmSync(home, { recursive: true, force: true });
    }
  });

  it('names a course to share a lab with only when that course exists and its key is listed', () => {
    for (const c of courses.filter((x) => x.sharesLabWith)) {
      const other = courses.find((o) => o.id === c.sharesLabWith);
      assert.ok(other, `${c.id}: sharesLabWith ${c.sharesLabWith}`);
      assert.ok(other.sshKeys.every((k) => c.sshKeys.includes(k)), `${c.id} must list the ssh keys of ${other.id}`);
      assert.equal(c.sshKeys.indexOf(c.sshKeys.find((k) => !other.sshKeys.includes(k))), 0, `${c.id}: its own key comes first`);
    }
  });
});

describe('the assembled lab folder', () => {
  for (const c of courses) {
    it(`${c.id}: fills in every placeholder and keeps LF line endings`, () => {
      for (const [rel, text] of renderCoreLab(c)) {
        assert.doesNotMatch(text, /@@[A-Z0-9_]+@@/, rel);
        assert.ok(!text.includes('\r'), `${rel} has a carriage return`);
      }
      const lab = renderCoreLab(c);
      assert.ok(lab.has(c.cmd), 'the command is named after the course');
      assert.match(lab.get(c.cmd), new RegExp(`^Usage: sudo ${c.cmd} <command>`, 'm'));
      assert.match(lab.get(c.cmd), new RegExp(`echo "${c.code}1 \\$CHECK_TARGET \\$BITS"`));
      assert.match(lab.get('lib.sh'), new RegExp(`/etc/${c.cmd}-lab\\.conf`));
    });

    it(`${c.id}: reads the installed lab hash from the node state line`, () => {
      assert.match(nodeStateScript(c), new RegExp(`command -v ${c.cmd} `));
      assert.match(nodeStateScript(c), new RegExp(`~/${c.remoteLabDir}/\\.lab-hash`));
      assert.equal(parseNodeState('NODE w1 ok\nNODE w2 ok\nCLI 0123456789ab').cliHash, '0123456789ab');
      assert.equal(parseNodeState('CLI missing').cliInstalled, false);
      assert.equal(parseNodeState('CLI unknown').cliInstalled, true);
    });

    it(`${c.id}: the command on cp1 computes the same hash as the app`, { skip: hasBash ? false : 'bash with sha256sum not available' }, () => {
      const dir = assembleLab(c, mkdtempSync(join(tmpdir(), `lab-${c.id}-`)));
      try {
        assert.ok(!existsSync(join(dir, '.lab-hash')));
        const res = spawnSync('bash', [join(dir, c.cmd).replace(/\\/g, '/'), 'hash'], { encoding: 'utf8' });
        assert.equal(res.stdout.trim(), computeLabHash(c), res.stderr);
      } finally {
        rmSync(dir, { recursive: true, force: true });
      }
    });
  }
});
