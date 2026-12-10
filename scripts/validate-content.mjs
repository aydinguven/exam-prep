// Checks the content of every course for structural mistakes.
//   npm run validate            every course, and that courses can share one lab cluster
//   npm run validate -- <course>   one course
import { readFileSync, readdirSync, existsSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parse, parseAllDocuments } from 'yaml';
import { coursesFromArgs, loadCourses, renderCoreLab, ROOT } from './courses.mjs';
import { checkQuestion, examQuestionSpread } from './question-rules.mjs';

const read = (p) => readFileSync(p, 'utf8');

/** Every .sh file under dir, as paths relative to it. */
function shellFiles(dir, skip = []) {
  const out = [];
  const walk = (rel) => {
    for (const name of readdirSync(join(dir, rel))) {
      const r = rel ? `${rel}/${name}` : name;
      if (skip.includes(r)) continue;
      if (statSync(join(dir, r)).isDirectory()) walk(r);
      else if (name.endsWith('.sh')) out.push(r);
    }
  };
  walk('');
  return out;
}

/**
 * An AWS lab task: task.mjs instead of shell scripts, one check function per "## Checks" line,
 * a cost line, and names that the complete cleanup can find.
 */
async function validateAwsTask(course, id, dir, data, checks, where, { err, noCRLF }) {
  const errs = [];
  if (typeof data.cost !== 'string' || data.cost.trim().length < 10) errs.push('needs a "cost:" line saying what the task costs while it exists');
  for (const f of readdirSync(dir)) if (f.endsWith('.sh')) errs.push(`${f}: an AWS lab task has task.mjs, not shell scripts`);
  const file = join(dir, 'task.mjs');
  if (!existsSync(file)) errs.push('missing task.mjs');
  else {
    noCRLF(file, `${where}/task.mjs`);
    const text = read(file);
    try {
      const mod = await import(pathToFileURL(file).href);
      for (const fn of ['setup', 'reset']) if (typeof mod[fn] !== 'function') errs.push(`task.mjs does not export ${fn}()`);
      if (!Array.isArray(mod.checks) || mod.checks.some((c) => typeof c !== 'function')) errs.push('task.mjs must export checks, a list of functions');
      else if (mod.checks.length !== checks.length) errs.push(`task.mjs has ${mod.checks.length} checks but task.md lists ${checks.length}`);
    } catch (e) {
      errs.push(`task.mjs does not load: ${e.message.split('\n')[0]}`);
    }
    // Names the user is told to create must be found by the complete cleanup.
    for (const m of text.matchAll(/lab\.name\(['"]([^'"]+)['"]\)/g)) if (!/^[a-z0-9-]+$/.test(m[1])) errs.push(`lab.name("${m[1]}"): use lower-case letters, digits and -`);
  }
  for (const e of errs) err(where, e);
}

async function validateCourse(course) {
const errors = [];
const warnings = [];
const err = (where, msg) => errors.push(`${where}: ${msg}`);
const warn = (where, msg) => warnings.push(`${where}: ${msg}`);

// Curriculum ids, from course.json.
const domains = new Map();
const competencyDomain = new Map();
for (const d of course.domains ?? []) {
  if (domains.has(d.id)) err('course.json', `duplicate domain "${d.id}"`);
  domains.set(d.id, Number(d.weight));
  for (const c of d.competencies ?? []) {
    if (competencyDomain.has(c.id)) err('course.json', `duplicate competency "${c.id}"`);
    competencyDomain.set(c.id, d.id);
  }
}
if (domains.size === 0) err('course.json', 'no domains');
const weightSum = [...domains.values()].reduce((s, w) => s + w, 0);
if (weightSum !== 100) err('course.json', `domain weights sum to ${weightSum}, not 100`);

const ALLOWED = (course.docs?.allowed ?? []).map((r) => new RegExp(r));
const allowedUrl = (u) => ALLOWED.some((r) => r.test(u));

function frontmatter(text, where) {
  const m = /^---\r?\n([\s\S]*?)\r?\n---\r?\n?([\s\S]*)$/.exec(text);
  if (!m) {
    err(where, 'missing frontmatter');
    return { data: {}, body: text };
  }
  try {
    return { data: parse(m[1]) ?? {}, body: m[2] };
  } catch (e) {
    err(where, `frontmatter is not valid YAML: ${e.message}`);
    return { data: {}, body: m[2] };
  }
}

function sections(body, level) {
  const marker = '#'.repeat(level) + ' ';
  const out = [];
  let cur = null;
  let fence = false;
  for (const line of body.split(/\r?\n/)) {
    if (/^\s*(```|~~~)/.test(line)) fence = !fence;
    if (!fence && line.startsWith(marker)) {
      if (cur) out.push(cur);
      cur = { title: line.slice(marker.length).trim(), lines: [] };
    } else if (cur) cur.lines.push(line);
  }
  if (cur) out.push(cur);
  return out.map((s) => ({ title: s.title, text: s.lines.join('\n').trim() }));
}

/** Parses fenced yaml blocks; reports broken ones. */
function checkMarkdown(text, where) {
  const fences = (text.match(/^\s*```/gm) ?? []).length;
  if (fences % 2) err(where, 'unbalanced code fences');
  for (const [, lang, code] of text.matchAll(/^[ \t]*```(\w*)\r?\n([\s\S]*?)^[ \t]*```/gm)) {
    if (lang !== 'yaml' && lang !== 'yml') continue;
    for (const doc of parseAllDocuments(code)) {
      if (doc.errors.length) err(where, `invalid YAML block: ${doc.errors[0].message.split('\n')[0]}`);
    }
  }
  for (const [, url] of text.matchAll(/\]\((https?:\/\/[^)\s]+)\)/g)) {
    if (!allowedUrl(url)) warn(where, `link is not on an exam-allowed site: ${url}`);
  }
  if (/—/.test(text)) warn(where, 'contains an em dash');
}

function noCRLF(path, where) {
  if (read(path).includes('\r\n')) err(where, 'has CRLF line endings (must be LF)');
}

// ---- Lessons ----
const lessonDir = join(course.dir, 'lessons');
const lessonIds = new Set();
for (const f of readdirSync(lessonDir).filter((f) => f.endsWith('.md'))) {
  const where = `lessons/${f}`;
  const { data, body } = frontmatter(read(join(lessonDir, f)), where);
  if (data.id !== f.replace(/\.md$/, '')) err(where, `id "${data.id}" does not match the file name`);
  if (!competencyDomain.has(data.competency)) err(where, `unknown competency "${data.competency}"`);
  else if (competencyDomain.get(data.competency) !== data.domain) err(where, `domain "${data.domain}" does not own competency "${data.competency}"`);
  if (!data.title) err(where, 'missing title');
  if (lessonIds.has(data.id)) err(where, 'duplicate id');
  lessonIds.add(data.id);
  checkMarkdown(body, where);
  const words = body.split(/\s+/).length;
  if (words < 350) warn(where, `short lesson (${words} words)`);
}
for (const [cid] of competencyDomain) if (!lessonIds.has(cid)) warn('lessons', `no lesson for competency ${cid}`);

// ---- Guides ----
const guideDir = join(course.dir, 'guide');
const guideIds = new Set();
for (const f of readdirSync(guideDir).filter((f) => f.endsWith('.md'))) {
  const { data, body } = frontmatter(read(join(guideDir, f)), `guide/${f}`);
  guideIds.add(String(data.id ?? f.replace(/\.md$/, '')));
  checkMarkdown(body, `guide/${f}`);
}

// ---- Tasks ----
const taskDir = course.tasksDir;
const tasks = new Map();
if (!course.hasTasks && existsSync(taskDir)) err('lab/tasks', 'a course with "lab": false cannot have tasks');
for (const id of (course.hasTasks && existsSync(taskDir) ? readdirSync(taskDir) : []).filter((d) => statSync(join(taskDir, d)).isDirectory())) {
  const where = `tasks/${id}`;
  const dir = join(taskDir, id);
  const md = join(dir, 'task.md');
  if (!existsSync(md)) {
    err(where, 'missing task.md');
    continue;
  }
  const { data, body } = frontmatter(read(md), where);
  if (data.id !== id) err(where, `id "${data.id}" does not match the folder name`);
  if (!competencyDomain.has(data.competency)) err(where, `unknown competency "${data.competency}"`);
  else if (competencyDomain.get(data.competency) !== data.domain) err(where, `domain "${data.domain}" does not own competency "${data.competency}"`);
  if (!(course.hasAwsLab ? ['aws'] : ['cp1', 'w1', 'w2']).includes(data.host)) err(where, `bad host "${data.host}"`);
  if (!['build', 'troubleshoot'].includes(data.kind)) err(where, `bad kind "${data.kind}"`);
  if (![1, 2, 3].includes(data.difficulty)) err(where, `bad difficulty "${data.difficulty}"`);
  if (!(data.minutes >= 3 && data.minutes <= 40)) err(where, `bad minutes "${data.minutes}"`);
  for (const d of data.docs ?? []) if (!d?.url || !allowedUrl(d.url)) err(where, `doc link not on an exam-allowed site: ${d?.url}`);
  const secs = Object.fromEntries(sections(body, 2).map((s) => [s.title.toLowerCase(), s.text]));
  for (const need of ['task', 'hints', 'checks', 'solution']) if (!secs[need]) err(where, `missing "## ${need}" section`);
  const hints = sections(secs.hints ?? '', 3);
  if (hints.length < 1) err(where, 'no hints');
  const checks = (secs.checks ?? '').split(/\r?\n/).filter((l) => /^\s*[-*] /.test(l));
  checkMarkdown(body, where);

  if (course.hasAwsLab) {
    await validateAwsTask(course, id, dir, data, checks, where, { err, noCRLF });
    tasks.set(id, data);
    continue;
  }
  for (const s of ['setup.sh', 'check.sh', 'reset.sh']) {
    const p = join(dir, s);
    if (!existsSync(p)) {
      err(where, `missing ${s}`);
      continue;
    }
    noCRLF(p, `${where}/${s}`);
    const text = read(p);
    if (!text.startsWith('#!/usr/bin/env bash')) err(`${where}/${s}`, 'missing bash shebang');
    if (!text.includes('source "$LAB_DIR/lib.sh"')) err(`${where}/${s}`, 'does not source lib.sh');
  }
  if (existsSync(join(dir, 'check.sh'))) {
    const n = read(join(dir, 'check.sh')).split('\n').filter((l) => /^check\s/.test(l)).length;
    if (n === 0) err(where, 'check.sh has no check lines');
    if (n !== checks.length) err(where, `check.sh has ${n} checks but task.md lists ${checks.length}`);
  }
  tasks.set(id, data);
}

// ---- Cards ----
const cardDir = join(course.dir, 'cards');
const cardIds = new Set();
for (const f of readdirSync(cardDir).filter((f) => f.endsWith('.yaml') && !f.startsWith('_'))) {
  const where = `cards/${f}`;
  let list;
  try {
    list = parse(read(join(cardDir, f)));
  } catch (e) {
    err(where, `not valid YAML: ${e.message.split('\n')[0]}`);
    continue;
  }
  if (!Array.isArray(list)) {
    err(where, 'must be a YAML list');
    continue;
  }
  for (const c of list) {
    const w = `${where} ${c?.id}`;
    if (!c?.id || !c.front || !c.back) err(w, 'card needs id, front and back');
    if (!competencyDomain.has(c?.competency)) err(w, `unknown competency "${c?.competency}"`);
    if (cardIds.has(c?.id)) err(w, 'duplicate card id');
    cardIds.add(c?.id);
    checkMarkdown(String(c?.back ?? ''), w);
  }
}

// ---- Questions ----
const questionDir = join(course.dir, 'questions');
const questions = new Map();
const addQuestion = (q, where, idRe) => {
  const w = `${where} ${q?.id}`;
  for (const m of checkQuestion(q, { competencyDomain, allowedUrl, idRe })) (m.warn ? warn : err)(w, m.text);
  if (questions.has(q?.id)) err(w, 'duplicate question id');
  questions.set(q?.id, q);
  for (const part of [q?.stem, q?.explain, ...(q?.options ?? []).flatMap((o) => [o?.text, o?.why])]) checkMarkdown(String(part ?? ''), w);
};
const practiceQuestions = [];
for (const f of existsSync(questionDir) ? readdirSync(questionDir).filter((f) => f.endsWith('.yaml') && !f.startsWith('_')) : []) {
  const where = `questions/${f}`;
  let list;
  try {
    list = parse(read(join(questionDir, f)));
  } catch (e) {
    err(where, `not valid YAML: ${e.message.split('\n')[0]}`);
    continue;
  }
  if (!Array.isArray(list)) {
    err(where, 'must be a YAML list');
    continue;
  }
  for (const q of list) {
    addQuestion(q, where, /^[a-z]+(-[a-z]+)+-q\d\d$/);
    if (q?.id && !String(q.id).startsWith(`${q.competency}-q`)) err(`${where} ${q.id}`, `id must start with its competency: ${q.competency}-qNN`);
    practiceQuestions.push(q);
  }
}
for (const [cid] of competencyDomain) {
  if (practiceQuestions.length && !practiceQuestions.some((q) => q?.competency === cid)) warn('questions', `no practice question for competency ${cid}`);
}

// ---- Exams ----
const examDir = join(course.dir, 'exams');
const examFiles = existsSync(examDir) ? readdirSync(examDir).filter((f) => f.endsWith('.yaml')) : [];
for (const f of examFiles) {
  const where = `exams/${f}`;
  let exam;
  try {
    exam = parse(read(join(examDir, f)));
  } catch (e) {
    err(where, `not valid YAML: ${e.message.split('\n')[0]}`);
    continue;
  }
  if (exam.id !== f.replace(/\.yaml$/, '')) err(where, `id "${exam.id}" does not match the file name`);
  if (Array.isArray(exam.questions)) {
    // An exam made of questions: they live in the exam file, apart from the practice questions.
    if (exam.tasks) err(where, 'an exam has tasks or questions, not both');
    if (!(exam.minutes > 0)) err(where, 'missing minutes');
    const x = String(exam.id).replace('exam-', '');
    for (const q of exam.questions) addQuestion(q, where, new RegExp(`^x${x}-\\d\\d$`));
    for (const m of examQuestionSpread(exam.questions, course.domains)) (m.warn ? warn : err)(where, m.text);
    continue;
  }
  if (!course.hasLab) {
    err(where, 'a course without lab machines needs an exam made of questions');
    continue;
  }
  const letter = String(exam.id).replace('exam-', '');
  const folderTasks = [...tasks.keys()].filter((t) => t.startsWith(`${course.examTaskPrefix}${letter}-`)).sort();
  const listed = (exam.tasks ?? []).map((t) => t.id);
  for (const t of listed) if (!tasks.has(t)) err(where, `task ${t} has no folder in lab/tasks`);
  for (const t of folderTasks) if (!listed.includes(t)) err(where, `lab/tasks/${t} is not listed in the exam (${course.cmd} check-exam would still score it)`);
  const total = (exam.tasks ?? []).reduce((s, t) => s + t.points, 0);
  if (total !== 100) err(where, `points sum to ${total}, not 100`);
  const byDomain = {};
  for (const t of exam.tasks ?? []) {
    const d = tasks.get(t.id)?.domain;
    byDomain[d] = (byDomain[d] ?? 0) + t.points;
  }
  for (const [d, weight] of domains) {
    if (weight && (byDomain[d] ?? 0) !== weight) err(where, `${d} carries ${byDomain[d] ?? 0} points, the exam weight is ${weight}`);
  }
}

// ---- Lab tooling ----
if (course.labKind === 'none' && course.cli) err('course.json', 'a course with "lab": false has no "cli"');
if (course.hasAwsLab && !/^[A-Z][A-Z0-9]*$/.test(course.code ?? '')) err('course.json', `an AWS lab needs cli.code, upper-case letters and digits (got "${course.code}")`);
if (course.hasLab) {
for (const f of shellFiles(course.labDir, ['tasks'])) noCRLF(join(course.labDir, f), `lab/${f}`);
try {
  for (const [rel, text] of renderCoreLab(course)) {
    if (/@@[A-Z0-9_]+@@/.test(text)) err(`lab/${rel}`, 'a placeholder was not filled in');
    if (existsSync(join(course.labDir, rel))) err(`lab/${rel}`, 'has the name of a shared lab script');
  }
} catch (e) {
  err('lab', e.message);
}
}

// ---- Manifest ----
const examIds = new Set(examFiles.map((f) => f.replace(/\.yaml$/, '')));
for (const g of course.guides ?? []) if (!guideIds.has(g.id)) err('course.json', `guides lists "${g.id}", which has no page in guide/`);
if (course.hasLab) {
if (!(course.guides ?? []).some((g) => g.id === course.clusterGuide)) err('course.json', `clusterGuide "${course.clusterGuide}" is not one of guides`);
if (!/^[a-z][a-z0-9]*$/.test(course.cmd ?? '')) err('course.json', `cli.cmd "${course.cmd}" must be lower-case letters and digits`);
if (!/^[A-Z][A-Z0-9]*$/.test(course.code ?? '')) err('course.json', `cli.code "${course.code}" must be upper-case letters and digits`);
if (!/^[a-z][a-z0-9-]*$/.test(course.remoteLabDir ?? '')) err('course.json', `cli.remoteLabDir "${course.remoteLabDir}" is not a plain folder name`);
if (!Array.isArray(course.sshKeys) || course.sshKeys.some((k) => !/^[A-Za-z0-9_-]+$/.test(k))) err('course.json', 'cli.sshKeys must be plain file names');
for (const c of competencyDomain.keys()) {
  if (new RegExp(`^${course.examTaskPrefix}[ab]$`).test(c)) err('course.json', `competency "${c}" looks like a mock exam task prefix`);
}
}
(course.plan?.days ?? []).forEach((day, i) => {
  const where = `course.json plan day ${i + 1}`;
  for (const c of [...(day.competencies ?? []), ...(day.lessonsOnly ?? []), ...(day.tasksOnly ?? [])]) {
    if (!competencyDomain.has(c)) err(where, `unknown competency "${c}"`);
  }
  for (const g of day.guides ?? []) if (!guideIds.has(g)) err(where, `unknown guide "${g}"`);
  if (day.exam && !examIds.has(day.exam)) err(where, `unknown exam "${day.exam}"`);
});
const planned = new Set((course.plan?.days ?? []).flatMap((d) => [...(d.competencies ?? []), ...(d.lessonsOnly ?? [])]));
for (const c of competencyDomain.keys()) if (!planned.has(c)) warn('course.json', `competency ${c} is in no plan day`);

// ---- Report ----
const practice = [...tasks.entries()].filter(([id]) => !course.isExamTask(id));
const per = {};
for (const [, t] of practice) per[t.domain] = (per[t.domain] ?? 0) + 1;
console.log(`${course.name} (courses/${course.id})`);
console.log(`Lessons: ${lessonIds.size}   Practice tasks: ${practice.length}   Exam tasks: ${tasks.size - practice.length}   Cards: ${cardIds.size}   Exams: ${examFiles.length}`);
if (course.hasTasks) console.log('Practice tasks by domain:', JSON.stringify(per));
if (questions.size) {
  const perQ = {};
  for (const q of practiceQuestions) perQ[competencyDomain.get(q?.competency)] = (perQ[competencyDomain.get(q?.competency)] ?? 0) + 1;
  console.log(`Practice questions: ${practiceQuestions.length}   Exam questions: ${questions.size - practiceQuestions.length}`);
  console.log('Practice questions by domain:', JSON.stringify(perQ));
}
if (warnings.length) console.log(`\n${warnings.length} warning(s):\n  ` + warnings.join('\n  '));
if (errors.length) console.log(`\n${errors.length} error(s):\n  ` + errors.join('\n  '));
console.log();
return { errors: errors.length, taskIds: [...tasks.keys()], prefixes: [...new Set([...competencyDomain.keys()].map((c) => c.split('-')[0]))] };
}

/**
 * Courses may be installed on the same lab cluster and are served by one app, so nothing that
 * names a course on cp1, on the Proxmox host or in the browser may be used twice.
 */
function validateTogether(everyCourse, results) {
  const errors = [];
  // A course without a lab has no names on cp1 or on the Proxmox host.
  const all = everyCourse.filter((c) => c.hasLab);
  const unique = (label, value) => {
    const seen = new Map();
    for (const c of all) {
      for (const v of [value(c)].flat()) {
        if (seen.has(v)) errors.push(`${label} "${v}" is used by ${seen.get(v)} and ${c.id}`);
        else seen.set(v, c.id);
      }
    }
  };
  unique('command', (c) => c.cmd);
  unique('result code', (c) => c.code);
  unique('lab folder on cp1', (c) => c.remoteLabDir);
  unique('VM id', (c) => [c.lab.idTemplate, c.lab.idCp1, c.lab.idW1, c.lab.idW2]);
  unique('address', (c) => [c.lab.ipCp1, c.lab.ipW1, c.lab.ipW2]);
  // Task ids are also namespaces on the cluster, and start with a competency prefix or the exam prefix.
  unique('task id prefix', (c) => [...(results.get(c.id)?.prefixes ?? []), `${c.examTaskPrefix}a`, `${c.examTaskPrefix}b`]);
  unique('task id', (c) => results.get(c.id)?.taskIds ?? []);
  for (const c of everyCourse) {
    if (c.sharesLabWith && !all.some((o) => o.id === c.sharesLabWith)) errors.push(`${c.id}: sharesLabWith names "${c.sharesLabWith}", which is not a course`);
  }
  return errors;
}

let failed = 0;
for (const f of ['lab/trainer', 'lab/lib.sh', 'lab/install.sh', 'lab/proxmox/create-lab.sh', 'lab/proxmox/snap.sh']) {
  if (read(join(ROOT, f)).includes('\r\n')) {
    console.log(`${f}: has CRLF line endings (must be LF)`);
    failed++;
  }
}

const selected = coursesFromArgs();
const results = new Map();
for (const course of selected) {
  const r = await validateCourse(course);
  results.set(course.id, r);
  failed += r.errors;
}
if (selected.length === loadCourses().length && selected.length > 1) {
  const together = validateTogether(selected, results);
  if (together.length) console.log(`Courses clash:\n  ` + together.join('\n  ') + '\n');
  failed += together.length;
}

if (failed) {
  console.log(`${failed} error(s).`);
  process.exit(1);
}
console.log('Content is valid.');
