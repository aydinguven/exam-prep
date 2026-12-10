// res-decouple-01: configure a dead-letter queue. Setup makes both queues (default settings)
// rather than asking the user to create one: a deleted queue's name cannot be reused for 60 s.
const ORDERS = 'examprep-orders';
const DLQ = 'examprep-orders-dlq';

const urlOf = async (lab, name) => (await lab.find('sqs', 'get-queue-url', '--queue-name', name))?.QueueUrl ?? null;
const arnOf = (lab, name) => `arn:aws:sqs:${lab.region}:${lab.account}:${name}`;

async function attributes(lab, name) {
  const url = await urlOf(lab, name);
  if (!url) lab.fail(`no queue named ${name}`, `the queue ${name} (run Setup)`);
  return (await lab.call('sqs', 'get-queue-attributes', '--queue-url', url, '--attribute-names', 'All')).Attributes ?? {};
}

/** Creates the queue, or puts it back to the defaults this task starts from. */
async function freshQueue(lab, name) {
  const url = await urlOf(lab, name);
  if (!url) {
    await lab.call('sqs', 'create-queue', '--queue-name', name, '--tags', { [lab.tagKey]: lab.course });
    return;
  }
  await lab.call('sqs', 'set-queue-attributes', '--queue-url', url, '--attributes', {
    VisibilityTimeout: '30',
    MessageRetentionPeriod: '345600',
    RedrivePolicy: '',
    RedriveAllowPolicy: '',
  });
}

export async function setup(lab) {
  await freshQueue(lab, DLQ);
  await freshQueue(lab, ORDERS);
  lab.log(`Queues ${ORDERS} and ${DLQ} are ready with default settings.`);
}

export async function reset(lab) {
  for (const name of [ORDERS, DLQ]) {
    const url = await urlOf(lab, name);
    if (url) await lab.gone('sqs', 'delete-queue', '--queue-url', url);
  }
}

const parse = (text) => {
  try {
    return JSON.parse(text || 'null');
  } catch {
    return null;
  }
};

export const checks = [
  async (lab) => {
    const a = await attributes(lab, DLQ);
    lab.expect(Number(a.MessageRetentionPeriod), 1209600, 'MessageRetentionPeriod');
  },
  async (lab) => {
    const a = await attributes(lab, ORDERS);
    lab.expect(Number(a.VisibilityTimeout), 120, 'VisibilityTimeout');
  },
  async (lab) => {
    const p = parse((await attributes(lab, ORDERS)).RedrivePolicy);
    if (!p) lab.fail('no redrive policy on examprep-orders', `a redrive policy to ${DLQ} with maxReceiveCount 3`);
    lab.expect(p.deadLetterTargetArn, arnOf(lab, DLQ), 'deadLetterTargetArn');
    lab.expect(Number(p.maxReceiveCount), 3, 'maxReceiveCount');
  },
  async (lab) => {
    const p = parse((await attributes(lab, DLQ)).RedriveAllowPolicy);
    if (!p) lab.fail('no redrive allow policy on examprep-orders-dlq (any queue may use it)', 'redrivePermission byQueue for examprep-orders only');
    lab.expect(p.redrivePermission, 'byQueue', 'redrivePermission');
    lab.expect(p.sourceQueueArns, [arnOf(lab, ORDERS)], 'sourceQueueArns');
  },
];
