// Courses with questions: the rules a question must follow, and how the app marks answers,
// scores an exam made of questions and counts practice towards readiness.
import { after, before, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createServer } from 'vite';
import { loadCourses } from '../scripts/courses.mjs';
import { checkQuestion, domainShare, examQuestionSpread } from '../scripts/question-rules.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const yamlFiles = (dir) => (existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith('.yaml')) : []);

describe('question rules', () => {
  const ctx = {
    competencyDomain: new Map([['topic-one', 'first'], ['topic-two', 'second']]),
    allowedUrl: (u) => u.startsWith('https://docs.example.com/'),
    idRe: /^topic-[a-z]+-q\d\d$/,
  };
  const option = (text, correct) => ({ text, why: `Because of ${text}.`, ...(correct ? { correct: true } : {}) });
  const good = () => ({
    id: 'topic-one-q01',
    competency: 'topic-one',
    difficulty: 2,
    stem: 'A company needs one of four things and has stated a requirement.\n\nWhich one meets it?',
    options: [option('First', false), option('Second', true), option('Third', false), option('Fourth', false)],
    explain: 'The second one.',
  });
  const texts = (q) => checkQuestion(q, ctx).filter((m) => !m.warn).map((m) => m.text);

  it('accepts a well-formed question', () => {
    assert.deepEqual(checkQuestion(good(), ctx), []);
    const multi = good();
    multi.options = [option('A', true), option('B', false), option('C', true), option('D', false), option('E', false)];
    assert.deepEqual(checkQuestion(multi, ctx), []);
  });

  it('rejects the wrong number of options or of correct options', () => {
    const none = good();
    none.options.forEach((o) => delete o.correct);
    assert.match(texts(none).join(), /4 options with 0 correct/);
    const two = good();
    two.options[0].correct = true;
    assert.match(texts(two).join(), /4 options with 2 correct/);
    const three = good();
    three.options.pop();
    assert.match(texts(three).join(), /has 3 options/);
  });

  it('rejects missing reasons, repeated options, bad links and a stem that counts the answers', () => {
    const q = good();
    delete q.options[2].why;
    q.options[3].text = 'First';
    q.docs = [{ label: 'Elsewhere', url: 'https://example.org/x' }];
    q.stem += ' (Select TWO.)';
    q.competency = 'topic-nine';
    const found = texts(q).join('\n');
    assert.match(found, /option 3 has no why/);
    assert.match(found, /option 4 repeats another option/);
    assert.match(found, /doc link is not on an allowed site/);
    assert.match(found, /stem says how many to select/);
    assert.match(found, /unknown competency/);
    assert.equal(checkQuestion(null, ctx).length, 1);
  });

  it('shares an exam out by domain weight', () => {
    const domains = [
      { id: 'a', weight: 30, competencies: [{ id: 'a-x' }] },
      { id: 'b', weight: 26, competencies: [{ id: 'b-x' }] },
      { id: 'c', weight: 24, competencies: [{ id: 'c-x' }] },
      { id: 'd', weight: 20, competencies: [{ id: 'd-x' }] },
      { id: 'zero', weight: 0, competencies: [{ id: 'zero-x' }] },
    ];
    assert.deepEqual(domainShare(65, 30), { min: 19, max: 20 });
    assert.deepEqual(domainShare(65, 20), { min: 13, max: 13 });
    assert.deepEqual(domainShare(100, 26), { min: 26, max: 26 });
    const build = (counts) => Object.entries(counts).flatMap(([d, n]) => Array.from({ length: n }, () => ({ competency: `${d}-x`, options: [] })));
    assert.deepEqual(examQuestionSpread(build({ a: 20, b: 17, c: 15, d: 13 }), domains), []);
    assert.deepEqual(examQuestionSpread(build({ a: 19, b: 17, c: 16, d: 13 }), domains), []);
    assert.match(examQuestionSpread(build({ a: 21, b: 16, c: 15, d: 13 }), domains).map((m) => m.text).join(), /a has 21 questions.*asks for 19 or 20 of 65/);
    assert.match(examQuestionSpread(build({ a: 20, b: 17, c: 15, d: 12, zero: 1 }), domains).map((m) => m.text).join(), /d has 12 questions.*asks for 13 of 65/);
  });
});

for (const course of loadCourses()) {
  const hasQuestions = yamlFiles(join(course.dir, 'questions')).length > 0;
  if (!hasQuestions && course.hasLab) continue;

  describe(`${course.id}: questions in the app`, () => {
    let vite;
    let content;
    let scoring;
    let plan;

    before(async () => {
      globalThis.__EXAM_PREP_COURSE__ = course.id;
      vite = await createServer({ root, logLevel: 'silent', server: { middlewareMode: true }, appType: 'custom' });
      content = await vite.ssrLoadModule('/src/content/index.ts');
      scoring = await vite.ssrLoadModule('/src/lib/scoring.ts');
      plan = await vite.ssrLoadModule('/src/lib/plan.ts');
    });

    after(async () => {
      await vite?.close();
    });

    const rightAnswer = (q) => q.options.flatMap((o, i) => (o.correct ? [i] : []));
    const emptyProgress = () => ({ lessons: {}, tasks: {}, questions: {}, cards: {}, exams: {} });

    it('loads every question with a domain and keeps exam questions out of practice', () => {
      const domains = new Set(course.domains.map((d) => d.id));
      const examQuestions = content.exams.flatMap((e) => e.questions);
      assert.ok(content.questions.length + examQuestions.length > 0, 'the course has questions');
      for (const q of [...content.questions, ...examQuestions]) {
        assert.ok(domains.has(q.domain), `${q.id} has domain ${q.domain}`);
        assert.ok(q.options.some((o) => o.correct), `${q.id} has a correct option`);
      }
      const practice = new Set(content.questions.map((q) => q.id));
      assert.equal(practice.size, content.questions.length, 'practice question ids are unique');
      for (const q of examQuestions) assert.equal(practice.has(q.id), false, `${q.id} is also a practice question`);
    });

    it('marks an answer right only when exactly the correct options are chosen', () => {
      for (const q of [...content.questions, ...content.exams.flatMap((e) => e.questions)]) {
        const right = rightAnswer(q);
        const wrong = q.options.findIndex((o) => !o.correct);
        assert.equal(scoring.correctCount(q), right.length);
        assert.equal(scoring.isCorrect(q, right), true, q.id);
        assert.equal(scoring.isCorrect(q, [...right].reverse()), true, q.id);
        assert.equal(scoring.isCorrect(q, undefined), false);
        assert.equal(scoring.isCorrect(q, []), false);
        assert.equal(scoring.isCorrect(q, [...right, wrong]), false, `${q.id}: one option too many`);
        assert.equal(scoring.isCorrect(q, [...right.slice(1), wrong]), false, `${q.id}: one right option swapped for a wrong one`);
        if (right.length > 1) assert.equal(scoring.isCorrect(q, right.slice(1)), false, `${q.id}: no partial credit`);
      }
    });

    it('scores an exam made of questions by right answers, per domain', () => {
      for (const exam of content.exams.filter((e) => e.questions.length)) {
        assert.equal(content.examSize(exam), exam.questions.length);
        const all = Object.fromEntries(exam.questions.map((q) => [q.id, rightAnswer(q)]));
        const full = scoring.scoreExam(exam, scoring.gradeAnswers(exam, all));
        assert.equal(Math.round(full.score), 100);
        for (const d of full.byDomain) assert.equal(d.earned, d.possible);
        assert.equal(full.byDomain.reduce((s, d) => s + d.possible, 0), exam.questions.length);

        const none = scoring.scoreExam(exam, scoring.gradeAnswers(exam, {}));
        assert.equal(none.score, 0);

        // Only the first ten right, the rest unanswered.
        const some = Object.fromEntries(exam.questions.slice(0, 10).map((q) => [q.id, rightAnswer(q)]));
        const part = scoring.scoreExam(exam, scoring.gradeAnswers(exam, some));
        assert.ok(Math.abs(part.score - (10 / exam.questions.length) * 100) < 1e-9);
        assert.equal(part.byDomain.reduce((s, d) => s + d.earned, 0), 10);
      }
    });

    it('counts a practice question by its latest answer', () => {
      const at = '2026-01-01T00:00:00.000Z';
      assert.equal(scoring.questionStatus(undefined), 'new');
      assert.equal(scoring.questionStatus([{ at, picked: [0], correct: true }]), 'passed');
      assert.equal(scoring.questionStatus([{ at, picked: [0], correct: true }, { at, picked: [1], correct: false }]), 'partial');
      assert.equal(scoring.questionStatus([{ at, picked: [1], correct: false }, { at, picked: [0], correct: true }]), 'passed');

      const p = emptyProgress();
      assert.equal(scoring.overallReadiness(p), 0);
      for (const q of content.questions) p.questions[q.id] = [{ at, picked: rightAnswer(q), correct: true }];
      for (const l of content.lessons) p.lessons[l.id] = at;
      for (const t of content.tasks) p.tasks[t.id] = [{ at, bits: '1', seconds: 1, solutionSeen: false, hintsUsed: 0 }];
      const d = course.domains.find((x) => x.weight > 0 && content.questions.some((q) => x.competencies.some((c) => c.id === q.competency)));
      if (d) {
        const r = scoring.domainReadiness(p, d.id);
        assert.equal(r.questionsRight, r.questionsTotal);
        assert.ok(r.questionsTotal > 0);
      }
      // One wrong latest answer lowers readiness.
      const before = scoring.overallReadiness(p);
      const first = content.questions[0];
      if (first) {
        p.questions[first.id].push({ at, picked: [], correct: false });
        assert.ok(scoring.overallReadiness(p) < before);
      }
    });

    it('puts the questions of each competency into the study plan', () => {
      const days = course.plan.days.length;
      const full = plan.buildPlan('2026-01-01', new Date(Date.UTC(2026, 0, days)).toISOString().slice(0, 10));
      assert.equal(full.length, days);
      const items = full.flatMap((d) => d.items).filter((i) => i.type === 'questions');
      const planned = new Set(course.plan.days.flatMap((d) => d.competencies ?? []));
      const withQuestions = new Set(content.questions.map((q) => q.competency).filter((c) => planned.has(c)));
      assert.deepEqual(new Set(items.map((i) => i.competency)), withQuestions);
      for (const span of [1, 5, days, days + 9]) {
        const p = plan.buildPlan('2026-01-01', new Date(Date.UTC(2026, 0, span)).toISOString().slice(0, 10));
        assert.equal(p.length, span);
        for (const day of p) assert.equal(new Set(day.items.map((i) => i.id)).size, day.items.length, `duplicate items on day ${day.index} of ${span}`);
      }
    });
  });
}
