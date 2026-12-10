// res-serverless-01: SQS trigger for a Lambda function, the role's SQS permissions, reserved
// concurrency, and a visibility timeout of at least 6x the function timeout.
const NAME = 'examprep-jobs-worker';
const QUEUE = 'examprep-jobs';
const TIMEOUT = 30;
const SQS_MANAGED = 'arn:aws:iam::aws:policy/service-role/AWSLambdaSQSQueueExecutionRole';
const LOGS_MANAGED = 'arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole';
const TRUST = {
  Version: '2012-10-17',
  Statement: [{ Effect: 'Allow', Principal: { Service: 'lambda.amazonaws.com' }, Action: 'sts:AssumeRole' }],
};
const CODE = `import json


def handler(event, context):
    for record in event.get("Records", []):
        print(json.dumps({"job": record.get("messageId"), "body": record.get("body")}))
    return {"processed": len(event.get("Records", []))}
`;

const queueArn = (lab) => `arn:aws:sqs:${lab.region}:${lab.account}:${QUEUE}`;
const urlOf = async (lab) => (await lab.find('sqs', 'get-queue-url', '--queue-name', QUEUE))?.QueueUrl ?? null;
const fn = async (lab) => lab.find('lambda', 'get-function', '--function-name', NAME);

async function mappings(lab) {
  const res = await lab.find('lambda', 'list-event-source-mappings', '--function-name', NAME);
  return res?.EventSourceMappings ?? [];
}

export async function setup(lab) {
  const url = await urlOf(lab);
  if (url) await lab.call('sqs', 'set-queue-attributes', '--queue-url', url, '--attributes', { VisibilityTimeout: '30' });
  else await lab.call('sqs', 'create-queue', '--queue-name', QUEUE, '--tags', { [lab.tagKey]: lab.course });

  const role = await lab.freshRole(NAME, TRUST);
  await lab.call('iam', 'attach-role-policy', '--role-name', NAME, '--policy-arn', LOGS_MANAGED);

  if (await fn(lab)) {
    for (const m of await mappings(lab)) await lab.gone('lambda', 'delete-event-source-mapping', '--uuid', m.UUID);
    await lab.gone('lambda', 'delete-function-concurrency', '--function-name', NAME);
  } else {
    lab.log('Creating the function (a new role can take a few seconds to be usable) ...');
    const zip = lab.zipArg({ 'index.py': CODE });
    await lab.retry(
      () => lab.call('lambda', 'create-function', '--function-name', NAME, '--runtime', 'python3.13', '--handler', 'index.handler',
        '--role', role.Arn, '--zip-file', zip, '--timeout', String(TIMEOUT), '--tags', `${lab.tagKey}=${lab.course}`).then(() => true),
      { seconds: 90, every: 5 },
    );
  }
  lab.log(`Queue ${QUEUE}, role ${NAME} and function ${NAME} are ready, not connected.`);
}

export async function reset(lab) {
  if (await fn(lab)) {
    for (const m of await mappings(lab)) await lab.gone('lambda', 'delete-event-source-mapping', '--uuid', m.UUID);
    await lab.gone('lambda', 'delete-function', '--function-name', NAME);
  }
  await lab.deleteRole(NAME);
  const url = await urlOf(lab);
  if (url) await lab.gone('sqs', 'delete-queue', '--queue-url', url);
  await lab.gone('logs', 'delete-log-group', '--log-group-name', `/aws/lambda/${NAME}`);
}

async function func(lab) {
  const f = await fn(lab);
  if (!f) lab.fail(`no function ${NAME}`, `the function ${NAME} (run Setup)`);
  return f;
}

export const checks = [
  async (lab) => {
    await func(lab);
    const ms = (await mappings(lab)).filter((m) => m.EventSourceArn === queueArn(lab));
    if (!ms.length) lab.fail(`no trigger from ${QUEUE}`, `an SQS trigger from ${queueArn(lab)}`);
    const m = ms[0];
    lab.expect(m.BatchSize, 10, 'BatchSize');
    lab.ok(['Enabled', 'Enabling', 'Creating', 'Updating'].includes(m.State), `trigger ${m.State}`, 'trigger Enabled');
  },
  async (lab) => {
    if (!(await lab.find('iam', 'get-role', '--role-name', NAME))) lab.fail(`no role ${NAME}`, `the role ${NAME} (run Setup)`);
    const { docs, arns } = await lab.rolePolicies(NAME);
    const missing = ['sqs:ReceiveMessage', 'sqs:DeleteMessage', 'sqs:GetQueueAttributes'].filter((a) => lab.policyDecision(docs, a, queueArn(lab)) !== 'allow');
    // The AWS managed policy grants all three; count it even where its document cannot be read.
    if (missing.length && !arns.includes(SQS_MANAGED)) lab.fail(`not allowed: ${missing.join(', ')}`, `sqs:ReceiveMessage, sqs:DeleteMessage, sqs:GetQueueAttributes on ${QUEUE}`);
  },
  async (lab) => {
    const f = await func(lab);
    lab.expect(f.Concurrency?.ReservedConcurrentExecutions ?? 'none', 5, 'reserved concurrency');
  },
  async (lab) => {
    const f = await func(lab);
    const timeout = f.Configuration?.Timeout ?? TIMEOUT;
    const url = await urlOf(lab);
    if (!url) lab.fail(`no queue ${QUEUE}`, `the queue ${QUEUE} (run Setup)`);
    const vt = Number((await lab.call('sqs', 'get-queue-attributes', '--queue-url', url, '--attribute-names', 'VisibilityTimeout')).Attributes?.VisibilityTimeout);
    lab.ok(vt >= 6 * timeout, `visibility timeout ${vt} s, function timeout ${timeout} s`, `at least ${6 * timeout} s`);
  },
];
