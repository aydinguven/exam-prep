// Deeper content review than validate-content.mjs: catches the mistakes that only show up on a
// live cluster otherwise. It only reports; nothing here fails the build.
//   npm run review              every course
//   npm run review -- <course>  one course
import { readFileSync, readdirSync, existsSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { parse, parseAllDocuments } from 'yaml';
import { coursesFromArgs, loadCourses } from './courses.mjs';

const read = (p) => readFileSync(p, 'utf8');
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// Namespaces a task may use besides its own: system and add-on namespaces.
const SHARED_NS = ['kube-system', 'kube-public', 'kube-node-lease', 'default', 'traefik', 'calico-system', 'tigera-operator', 'local-path-storage'];

/** Task id prefixes of a course: the first part of every competency id, plus the mock exam prefixes. */
const idPrefixes = (course) => [
  ...new Set(course.domains.flatMap((d) => d.competencies.map((c) => c.id.split('-')[0]))),
  `${course.examTaskPrefix}a`,
  `${course.examTaskPrefix}b`,
];

/**
 * A course without a lab: lessons, cards and questions. Looks at what validate-content.mjs does not:
 * lesson sections and length, questions that repeat, where the right answers sit, and the table per competency.
 */
function reviewQuestionCourse(course) {
  const problems = [];
  const note = (where, msg) => problems.push(`${where}: ${msg}`);
  const competencies = course.domains.flatMap((d) => d.competencies.map((c) => c.id));
  const list = (dir) => (existsSync(dir) ? readdirSync(dir).filter((x) => x.endsWith('.yaml') && !x.startsWith('_')) : []);

  const lessonDir = join(course.dir, 'lessons');
  for (const f of existsSync(lessonDir) ? readdirSync(lessonDir).filter((x) => x.endsWith('.md')) : []) {
    const text = read(join(lessonDir, f));
    const body = text.replace(/^---[\s\S]*?\n---\r?\n/, '');
    const heads = [...body.matchAll(/^## (.+)$/gm)].map((m) => m[1].trim());
    for (const need of ['The idea', 'Exam traps', 'How the exam asks it', 'Read more']) if (!heads.includes(need)) note(`lessons/${f}`, `missing "## ${need}"`);
    const words = body.split(/\s+/).length;
    if (words < 800 || words > 2000) note(`lessons/${f}`, `${words} words`);
    if (text.includes('\r')) note(`lessons/${f}`, 'carriage return');
  }

  const cardsPer = {};
  for (const f of list(join(course.dir, 'cards'))) {
    for (const c of parse(read(join(course.dir, 'cards', f))) ?? []) {
      if (!String(c.id).startsWith(`${c.competency}-c`)) note(`cards/${f}`, `${c.id} does not start with ${c.competency}-c`);
      cardsPer[c.competency] = (cardsPer[c.competency] ?? 0) + 1;
    }
  }

  // Questions: the practice files and the ones inside each exam.
  const sets = list(join(course.dir, 'questions')).map((f) => [`questions/${f}`, parse(read(join(course.dir, 'questions', f))) ?? []]);
  const examSets = list(join(course.dir, 'exams')).map((f) => [`exams/${f}`, parse(read(join(course.dir, 'exams', f)))?.questions ?? []]);
  const questionsPer = {};
  const stems = new Map();
  const firstWords = (q) => String(q.stem).toLowerCase().replace(/[^a-z0-9 ]/g, '').split(/\s+/).slice(0, 14).join(' ');
  for (const [where, qs] of [...sets, ...examSets]) {
    const at = [0, 0, 0, 0];
    let single = 0;
    for (const q of qs) {
      if (where.startsWith('questions/')) questionsPer[q.competency] = (questionsPer[q.competency] ?? 0) + 1;
      const key = firstWords(q);
      if (stems.has(key)) note(where, `${q.id} starts like ${stems.get(key)}`);
      stems.set(key, q.id);
      const right = (q.options ?? []).filter((o) => o.correct === true);
      // The exact text of a right answer should not sit in the stem.
      for (const o of right) if (String(q.stem).includes(String(o.text).trim())) note(where, `${q.id}: the stem contains a correct option word for word`);
      if ((q.options ?? []).length === 4) {
        single++;
        at[q.options.findIndex((o) => o.correct === true)]++;
      }
    }
    if (single >= 8 && Math.max(...at) > single / 2) note(where, `the right answer is in one position ${Math.max(...at)} times out of ${single} (${at.join('/')})`);
  }

  const width = Math.max(...competencies.map((c) => c.length), 10) + 2;
  console.log(`${course.name} (courses/${course.id})\n`);
  console.log(`${'competency'.padEnd(width)} lesson questions cards`);
  for (const c of competencies) {
    const lesson = existsSync(join(lessonDir, `${c}.md`)) ? 'yes' : ' - ';
    console.log(`${c.padEnd(width)} ${lesson}   ${String(questionsPer[c] ?? 0).padStart(7)}   ${String(cardsPer[c] ?? 0).padStart(3)}`);
  }
  console.log(`\nMock exam questions: ${examSets.map(([w, qs]) => `${qs.length} (${w})`).join(', ') || 'none'}`);
  console.log(problems.length ? `\n${problems.length} thing(s) to look at:\n  ` + problems.join('\n  ') : '\nNothing to flag.');
  console.log();
}

function reviewCourse(course, others) {
  const problems = [];
  const note = (where, msg) => problems.push(`${where}: ${msg}`);
  const competencies = course.domains.flatMap((d) => d.competencies.map((c) => c.id));
  const isExam = course.isExamTask;
  const cmd = course.cmd;
  /** Set in course.json when no task of the course may break a node or leave its own namespace. */
  const tame = course.review?.tasksNeverTouchNodes === true;

  // The other courses can share this lab cluster, so nothing here may use their names.
  const foreign = others.map((o) => ({
    name: o.name,
    id: new RegExp(`(^|[^a-z0-9-])(${idPrefixes(o).map(escapeRe).join('|')})-[a-z0-9-]*\\d\\d\\b`),
    path: new RegExp(`/opt/${o.cmd}(/|\\b)|/root/${o.cmd}-|(^|[^a-z0-9])${o.cmd}-backup|\\b${o.cmd} (setup|check|reset)`),
    // Documentation sites their exam allows and this one does not.
    hosts: o.docs.hosts.filter((h) => !course.docs.hosts.includes(h)),
  }));
  const foreignNotes = (where, text) => {
    for (const f of foreign) {
      if (f.id.test(text)) note(where, `mentions a ${f.name} id: ${f.id.exec(text)[0].trim()}`);
      for (const h of f.hosts) if (text.includes(h)) note(where, `links ${h}, which this exam does not allow`);
    }
  };

  const taskDir = course.tasksDir;
  const ids = readdirSync(taskDir).filter((d) => statSync(join(taskDir, d)).isDirectory());
  const nodePorts = new Map();

  for (const id of ids) {
    const dir = join(taskDir, id);
    const missing = ['task.md', 'setup.sh', 'check.sh', 'reset.sh'].filter((f) => !existsSync(join(dir, f)));
    if (missing.length) {
      note(id, `incomplete: missing ${missing.join(', ')}`);
      continue;
    }
    const md = read(join(dir, 'task.md'));
    const fm = parse(/^---\r?\n([\s\S]*?)\r?\n---/.exec(md)?.[1] ?? '') ?? {};
    const body = md.replace(/^---[\s\S]*?\n---\r?\n/, '');
    const competency = isExam(id) ? fm.competency : id.replace(/-\d+$/, '');
    if (!isExam(id) && fm.competency !== competency) note(id, `competency "${fm.competency}" does not match the id prefix`);
    if (!competencies.includes(fm.competency)) note(id, `unknown competency ${fm.competency}`);
    if (tame && fm.snapshot) note(id, 'snapshot must be false');
    if (tame && fm.host !== 'cp1') note(id, `host is ${fm.host}`);

    // Check bullets must equal the check descriptions, word for word, in order.
    const checksSection = /\n## Checks\s*\n([\s\S]*?)(\n## |$)/.exec(body)?.[1] ?? '';
    const bullets = checksSection.split(/\r?\n/).filter((l) => /^\s*[-*] /.test(l)).map((l) => l.replace(/^\s*[-*] /, '').trim());
    const checkSh = read(join(dir, 'check.sh'));
    const descs = [];
    for (const line of checkSh.split('\n')) {
      if (/^\s+check\s/.test(line)) note(id, 'a check line is indented');
      const m = /^check "((?:[^"\\]|\\.)*)"/.exec(line);
      if (/^check\s/.test(line) && !m) note(id, `check line without a double-quoted description: ${line.slice(0, 60)}`);
      if (m) descs.push(m[1].replace(/\\"/g, '"').replace(/\\\$/g, '$').replace(/\\`/g, '`'));
    }
    bullets.forEach((b, i) => {
      const plain = b.replace(/`/g, '');
      const d = (descs[i] ?? '').replace(/`/g, '');
      if (plain !== d) note(id, `check ${i + 1} wording differs:\n      task.md : ${b}\n      check.sh: ${descs[i]}`);
    });
    if (/\$[A-Za-z_{(]/.test(descs.join('\n'))) note(id, 'a check description contains a shell expansion');

    for (const s of ['setup.sh', 'check.sh', 'reset.sh']) {
      const text = read(join(dir, s));
      const where = `${id}/${s}`;
      if (text.includes('\r')) note(where, 'carriage return');
      if (/—/.test(text)) note(where, 'em dash');
      foreignNotes(where, text);
      for (const f of foreign) if (f.path.test(text)) note(where, `uses a ${f.name} path or command`);
      for (const m of text.matchAll(new RegExp(`/opt/${cmd}/([a-z0-9-]+)`, 'g'))) if (m[1] !== id) note(where, `uses /opt/${cmd}/${m[1]}`);
      for (const m of text.matchAll(new RegExp(`/root/${cmd}-backup/([a-z0-9-]+)`, 'g'))) if (m[1] !== id) note(where, `uses /root/${cmd}-backup/${m[1]}`);
      // Only kubectl and helm lines: `sysctl -n net.ipv4...` is not a namespace.
      const kubeLines = text.split('\n').filter((l) => /\b(kubectl|helm|k)\s/.test(l)).join('\n');
      for (const m of kubeLines.matchAll(/(?:-n|--namespace)[ =]"?([a-z][a-z0-9-]*)/g)) {
        const ns = m[1];
        if (ns !== id && !ns.startsWith(`${id}-`) && !SHARED_NS.includes(ns)) note(where, `works in namespace ${ns}`);
      }
      for (const m of text.matchAll(/nodePort["']?[:=]\s*"?(\d{5})/gi)) {
        nodePorts.set(m[1], [...(nodePorts.get(m[1]) ?? []), id]);
      }
      // Images built with rootless podman live in the lab user's store, so root must go through as_user.
      if (s !== 'setup.sh' && /(^|[^_a-z])podman /m.test(text.replace(/as_user\s+(['"])[\s\S]*?\1/g, '').replace(/^\s*#.*$/gm, ''))) {
        note(where, 'calls podman outside as_user');
      }
      if (s === 'check.sh') {
        // A multi-line single-quoted assignment (a probe script kept in a variable) is one assignment.
        const flat = text.replace(/^(export )?[A-Za-z_][A-Za-z0-9_]*='[^']*'/gm, 'X=1');
        const other = flat.split('\n').filter((l) => l.trim() && !/^(#|check\s|(export )?[A-Za-z_][A-Za-z0-9_]*=|export [A-Za-z_][A-Za-z0-9_ ]*$|source )/.test(l));
        if (other.length) note(where, `has lines that are neither check nor assignment: ${other[0].slice(0, 70)}`);
      }
      if (s === 'setup.sh') {
        // Heredoc manifests must be parseable YAML.
        for (const m of text.matchAll(/<<-?\s*'?([A-Z_]+)'?[^\n]*\n([\s\S]*?)\n\s*\1\b/g)) {
          const doc = m[2];
          // Helm templates are not plain YAML, and the YAML-repair tasks break YAML on purpose.
          if (!/^\s*(apiVersion|kind):/m.test(doc) || doc.includes('{{') || /-yaml-\d+$/.test(id)) continue;
          if (/\$\{?[A-Za-z_]/.test(doc) && !new RegExp(`<<-?\\s*'${m[1]}'`).test(m[0])) continue; // interpolated: skip
          for (const d of parseAllDocuments(doc)) {
            if (d.errors.length) note(where, `heredoc ${m[1]} is not valid YAML: ${d.errors[0].message.split('\n')[0]}`);
          }
        }
        if (tame && !new RegExp(`fresh_ns|/opt/${cmd}/`).test(text)) note(where, 'neither fresh_ns nor a task directory');
      }
      if (s === 'reset.sh') {
        const setup = read(join(dir, 'setup.sh'));
        if (/fresh_ns/.test(setup) && !/delete (namespace|ns)\b/.test(text)) note(where, 'setup creates a namespace, reset does not delete one');
        if (new RegExp(`/opt/${cmd}/`).test(setup) && !/rm -rf/.test(text)) note(where, `setup writes under /opt/${cmd}, reset does not remove it`);
        if (/podman/.test(setup + md) && !/podman rmi/.test(text)) note(where, 'image task without podman rmi in reset');
        if (/helm (upgrade|install)/.test(setup) && !/helm .*uninstall/.test(text)) note(where, 'setup installs a helm release, reset does not uninstall it');
        for (const longKind of ['customresourcedefinition', 'clusterrole', 'clusterrolebinding', 'persistentvolume', 'storageclass', 'priorityclass', 'ingressclass']) {
          const shortKind = { customresourcedefinition: 'crd', persistentvolume: 'pv' }[longKind] ?? longKind;
          const creates =
            new RegExp(`kind:\\s*${longKind}\\b`, 'i').test(setup + md) || new RegExp(`kubectl create (${shortKind}|${longKind})\\b`, 'i').test(setup + md);
          if (creates && !new RegExp(`delete[^\\n]*\\b(${shortKind}|${longKind})`, 'i').test(text)) {
            note(where, `task involves a ${longKind} but reset deletes none`);
          }
        }
      }
    }
    if (/nginx\.ingress\.kubernetes\.io|ingress-nginx/.test(md.replace(/ingress-nginx is retired[^\n]*/g, ''))) note(id, 'mentions ingress-nginx');
    if (/—/.test(md)) note(id, 'em dash in task.md');
    for (const f of foreign) for (const h of f.hosts) if (md.includes(h)) note(id, `links ${h}, which this exam does not allow`);
    for (const need of ['## Task', '## Hints', '## Checks', '## Solution']) if (!body.includes(`\n${need}`) && !body.startsWith(need)) note(id, `missing ${need}`);
    if (!/Why it works/i.test(body)) note(id, 'solution has no "Why it works"');
  }

  for (const [port, users] of nodePorts) {
    const uniq = [...new Set(users)];
    if (uniq.length > 1) note('nodePort', `${port} is used by ${uniq.join(', ')}`);
  }

  // Lessons: sections and length.
  const lessonDir = join(course.dir, 'lessons');
  const own = idPrefixes(course).slice(0, -2).map(escapeRe).join('|');
  const taskRef = new RegExp(`\\b((?:${own})-[a-z]+(?:-[a-z]+)*-\\d\\d|${escapeRe(course.examTaskPrefix)}[ab]-\\d\\d)\\b`, 'g');
  for (const f of existsSync(lessonDir) ? readdirSync(lessonDir).filter((x) => x.endsWith('.md')) : []) {
    const text = read(join(lessonDir, f));
    const body = text.replace(/^---[\s\S]*?\n---\r?\n/, '');
    const where = `lessons/${f}`;
    const heads = [...body.matchAll(/^## (.+)$/gm)].map((m) => m[1].trim());
    // An exam without internet has no docs site to find things in: its lessons point at the system instead.
    const findIt = course.docs?.offline ? 'Find it on the system' : 'Find it in the docs';
    for (const need of ['The idea', 'Exam traps', findIt, 'Try it']) if (!heads.includes(need)) note(where, `missing "## ${need}"`);
    const words = body.split(/\s+/).length;
    if (words < 550 || words > 1500) note(where, `${words} words`);
    if (text.includes('\r')) note(where, 'carriage return');
    foreignNotes(where, body);
    for (const m of body.matchAll(taskRef)) {
      if (!ids.includes(m[1])) note(where, `refers to task ${m[1]}, which does not exist`);
    }
  }

  // Cards: id prefix must equal the competency; numbering without gaps is not required.
  const cardDir = join(course.dir, 'cards');
  const perCompetency = {};
  for (const f of existsSync(cardDir) ? readdirSync(cardDir).filter((x) => x.endsWith('.yaml') && !x.startsWith('_')) : []) {
    for (const c of parse(read(join(cardDir, f))) ?? []) {
      if (!String(c.id).startsWith(`${c.competency}-c`)) note(`cards/${f}`, `${c.id} does not start with ${c.competency}-c`);
      perCompetency[c.competency] = (perCompetency[c.competency] ?? 0) + 1;
    }
  }

  const perTask = {};
  for (const id of ids) if (!isExam(id)) perTask[id.replace(/-\d+$/, '')] = (perTask[id.replace(/-\d+$/, '')] ?? 0) + 1;
  const width = Math.max(...competencies.map((c) => c.length), 10) + 2;
  console.log(`${course.name} (courses/${course.id})\n`);
  console.log(`${'competency'.padEnd(width)} lesson tasks cards`);
  for (const c of competencies) {
    const lesson = existsSync(join(lessonDir, `${c}.md`)) ? 'yes' : ' - ';
    console.log(`${c.padEnd(width)} ${lesson}   ${String(perTask[c] ?? 0).padStart(3)}   ${String(perCompetency[c] ?? 0).padStart(3)}`);
  }
  const examCount = (letter) => ids.filter((i) => i.startsWith(`${course.examTaskPrefix}${letter}-`)).length;
  console.log(`\nMock exam tasks: ${examCount('a')} (A), ${examCount('b')} (B)`);
  console.log(problems.length ? `\n${problems.length} thing(s) to look at:\n  ` + problems.join('\n  ') : '\nNothing to flag.');
  console.log();
}

// Names on a lab cluster only clash between courses that have a lab.
const all = loadCourses().filter((c) => c.hasLab);
for (const course of coursesFromArgs()) {
  if (!course.hasLab) reviewQuestionCourse(course);
  else reviewCourse(course, all.filter((o) => o.id !== course.id));
}
