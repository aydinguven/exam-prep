// rai-practices-01: an Amazon Bedrock guardrail with content filters, a denied topic, PII masking,
// and a published version. Setup removes any earlier guardrail of that name: the user builds it.
const NAME = 'examprep-support';

async function find(lab) {
  const res = await lab.call('bedrock', 'list-guardrails');
  return (res.guardrails ?? []).find((g) => g.name === NAME) ?? null;
}

async function remove(lab) {
  const g = await find(lab);
  if (g) await lab.gone('bedrock', 'delete-guardrail', '--guardrail-identifier', g.id);
}

export async function setup(lab) {
  await remove(lab);
  lab.log(`No guardrail named ${NAME} in ${lab.region}: you create it.`);
}

export async function reset(lab) {
  await remove(lab);
}

async function draft(lab) {
  const g = await find(lab);
  if (!g) lab.fail(`no guardrail ${NAME} in ${lab.region}`, `the guardrail ${NAME}`);
  return lab.call('bedrock', 'get-guardrail', '--guardrail-identifier', g.id);
}

export const checks = [
  async (lab) => {
    const d = await draft(lab);
    const filters = d.contentPolicy?.filters ?? [];
    for (const type of ['HATE', 'INSULTS', 'SEXUAL', 'VIOLENCE']) {
      const f = filters.find((x) => x.type === type);
      if (!f) lab.fail(`no ${type} filter`, `${type} at HIGH for prompts and responses`);
      lab.expect([f.inputStrength, f.outputStrength], ['HIGH', 'HIGH'], `${type} input, output strength`);
      if (f.inputAction === 'NONE' || f.outputAction === 'NONE' || f.inputEnabled === false || f.outputEnabled === false) {
        lab.fail(`${type} only detects, it does not block`, `${type} blocking prompts and responses`);
      }
    }
  },
  async (lab) => {
    const d = await draft(lab);
    const topics = d.topicPolicy?.topics ?? [];
    const t = topics.find((x) => x.name.trim().toLowerCase() === 'investment advice');
    if (!t) lab.fail(topics.length ? `topics: ${topics.map((x) => x.name).join(', ')}` : 'no denied topics', 'a denied topic named Investment advice');
    lab.expect(t.type, 'DENY', 'topic type');
  },
  async (lab) => {
    const d = await draft(lab);
    const pii = d.sensitiveInformationPolicy?.piiEntities ?? [];
    for (const type of ['EMAIL', 'PHONE']) {
      const e = pii.find((x) => x.type === type);
      if (!e) lab.fail(`no ${type} filter`, `${type} with action ANONYMIZE`);
      lab.expect(e.action, 'ANONYMIZE', `${type} action`);
    }
  },
  async (lab) => {
    const g = await find(lab);
    if (!g) lab.fail(`no guardrail ${NAME}`, `the guardrail ${NAME}`);
    const res = await lab.call('bedrock', 'list-guardrails', '--guardrail-identifier', g.arn ?? g.id);
    const versions = (res.guardrails ?? []).map((x) => x.version).filter((v) => /^\d+$/.test(String(v)));
    lab.ok(versions.length > 0, 'only the working draft', 'a numbered version');
  },
];
