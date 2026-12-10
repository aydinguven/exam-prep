// gov-security-02: an inline policy that allows invoking exactly one foundation model.
const ROLE = 'examprep-chat-app';
const MODEL = 'amazon.nova-micro-v1:0';
const TRUST = {
  Version: '2012-10-17',
  Statement: [{ Effect: 'Allow', Principal: { Service: 'lambda.amazonaws.com' }, Action: 'sts:AssumeRole' }],
};

const modelArn = (lab, id) => `arn:aws:bedrock:${lab.region}::foundation-model/${id}`;

export async function setup(lab) {
  await lab.freshRole(ROLE, TRUST);
  lab.log(`Role ${ROLE} is ready, with no permissions.`);
}

export async function reset(lab) {
  await lab.deleteRole(ROLE);
}

async function docs(lab) {
  if (!(await lab.find('iam', 'get-role', '--role-name', ROLE))) lab.fail(`no role ${ROLE}`, `the role ${ROLE} (run Setup)`);
  return (await lab.rolePolicies(ROLE)).docs;
}

const allows = (lab, d, action, resource) => lab.policyDecision(d, action, resource) === 'allow';

export const checks = [
  async (lab) => {
    const d = await docs(lab);
    for (const action of ['bedrock:InvokeModel', 'bedrock:InvokeModelWithResponseStream']) {
      lab.ok(allows(lab, d, action, modelArn(lab, MODEL)), `${action} on ${MODEL} not allowed`, `${action} allowed on ${modelArn(lab, MODEL)}`);
    }
  },
  async (lab) => {
    const d = await docs(lab);
    for (const other of ['amazon.nova-pro-v1:0', 'anthropic.claude-3-haiku-20240307-v1:0', 'amazon.titan-embed-text-v2:0']) {
      lab.ok(!allows(lab, d, 'bedrock:InvokeModel', modelArn(lab, other)), `bedrock:InvokeModel allowed on ${other}`, `only ${MODEL}`);
    }
  },
  async (lab) => {
    const d = await docs(lab);
    for (const [action, resource] of [
      ['bedrock:UpdateGuardrail', `arn:aws:bedrock:${lab.region}:${lab.account}:guardrail/abc123`],
      ['bedrock:DeleteGuardrail', `arn:aws:bedrock:${lab.region}:${lab.account}:guardrail/abc123`],
      ['bedrock:CreateModelCustomizationJob', `arn:aws:bedrock:${lab.region}:${lab.account}:model-customization-job/x`],
      ['bedrock:PutModelInvocationLoggingConfiguration', '*'],
      ['bedrock:DeleteModelInvocationLoggingConfiguration', '*'],
      ['iam:PassRole', `arn:aws:iam::${lab.account}:role/anything`],
    ]) {
      lab.ok(!allows(lab, d, action, resource), `${action} is allowed`, 'nothing but invoking the one model');
    }
  },
];
