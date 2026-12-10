// What a multiple-choice or multiple-response question must look like. Used by validate-content.mjs
// for practice questions (courses/<id>/questions/*.yaml) and for the questions inside an exam file.

/** Allowed shapes: options -> correct options. */
const SHAPES = { 4: 1, 5: 2, 6: 3 };

/**
 * Problems of one question, as { text, warn? }.
 * ctx: competencyDomain (Map of competency -> domain), allowedUrl (url -> boolean), idRe (the id's pattern).
 */
export function checkQuestion(q, ctx) {
  const out = [];
  const err = (text) => out.push({ text });
  const warn = (text) => out.push({ text, warn: true });
  if (!q || typeof q !== 'object') return [{ text: 'is not a question' }];
  if (typeof q.id !== 'string' || !ctx.idRe.test(q.id)) err(`bad id (expected ${ctx.idRe})`);
  if (!ctx.competencyDomain.has(q.competency)) err(`unknown competency "${q.competency}"`);
  if (![1, 2, 3].includes(q.difficulty)) err(`bad difficulty "${q.difficulty}"`);
  if (typeof q.stem !== 'string' || q.stem.trim().length < 40) err('stem is missing or too short');
  else {
    if (!/\?\s*$/.test(q.stem.trim())) warn('stem does not end with a question');
    if (/\(\s*(select|choose)\b/i.test(q.stem)) err('stem says how many to select: the app adds that');
  }
  if (typeof q.explain !== 'string' || !q.explain.trim()) err('missing explain');
  const options = Array.isArray(q.options) ? q.options : [];
  const correct = options.filter((o) => o?.correct === true).length;
  if (!(options.length in SHAPES)) err(`has ${options.length} options (4, 5 or 6 allowed)`);
  else if (SHAPES[options.length] !== correct) err(`has ${options.length} options with ${correct} correct (needs ${SHAPES[options.length]})`);
  const seen = new Set();
  options.forEach((o, i) => {
    const n = `option ${i + 1}`;
    if (typeof o?.text !== 'string' || !o.text.trim()) err(`${n} has no text`);
    if (typeof o?.why !== 'string' || !o.why.trim()) err(`${n} has no why`);
    if (o && 'correct' in o && typeof o.correct !== 'boolean') err(`${n}: correct must be true or false`);
    const key = String(o?.text).trim().toLowerCase();
    if (seen.has(key)) err(`${n} repeats another option`);
    seen.add(key);
    if (/\b(all|none) of the above\b/i.test(String(o?.text))) err(`${n} is "all/none of the above"`);
  });
  // A correct option that is much longer than every wrong one gives itself away.
  const len = (o) => String(o?.text ?? '').length;
  const wrong = options.filter((o) => o?.correct !== true).map(len);
  const right = options.filter((o) => o?.correct === true).map(len);
  if (wrong.length && right.length && Math.min(...right) > 1.6 * Math.max(...wrong)) warn('the correct option is much longer than the others');
  for (const d of q.docs ?? []) if (!d?.label || !d?.url || !ctx.allowedUrl(d.url)) err(`doc link is not on an allowed site: ${d?.url}`);
  return out;
}

/**
 * How many of n questions an exam domain may have: its weight of n, rounded down or up.
 * (30% of 65 is 19.5: both 19 and 20 are that domain's share.)
 */
export function domainShare(n, weight) {
  const exact = (n * weight) / 100;
  return { min: Math.floor(exact + 1e-9), max: Math.ceil(exact - 1e-9) };
}

/** Problems of an exam's set of questions: domains in the exam's proportions, answers not all in one position. */
export function examQuestionSpread(questions, domains) {
  const out = [];
  const domainOf = new Map(domains.flatMap((d) => d.competencies.map((c) => [c.id, d.id])));
  const count = {};
  for (const q of questions) count[domainOf.get(q?.competency)] = (count[domainOf.get(q?.competency)] ?? 0) + 1;
  for (const d of domains.filter((x) => x.weight > 0)) {
    const { min, max } = domainShare(questions.length, d.weight);
    const have = count[d.id] ?? 0;
    if (have < min || have > max) {
      out.push({ text: `${d.id} has ${have} questions, its exam weight asks for ${min === max ? min : `${min} or ${max}`} of ${questions.length}` });
    }
  }
  for (const d of domains) for (const c of d.competencies) {
    if (d.weight > 0 && !questions.some((q) => q?.competency === c.id)) out.push({ text: `no question for competency ${c.id}`, warn: true });
  }
  const single = questions.filter((q) => q?.options?.length === 4);
  for (let i = 0; i < 4; i++) {
    const at = single.filter((q) => q.options[i]?.correct === true).length;
    if (single.length >= 12 && (at > single.length * 0.4 || at < single.length * 0.1)) {
      out.push({ text: `the correct answer is option ${i + 1} in ${at} of ${single.length} single-answer questions`, warn: true });
    }
  }
  return out;
}
