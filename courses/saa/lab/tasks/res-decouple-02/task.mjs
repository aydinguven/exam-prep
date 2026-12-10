// res-decouple-02: SNS to two SQS queues with raw delivery and topic-scoped queue policies.
const TOPIC = 'examprep-order-events';
const QUEUES = ['examprep-billing', 'examprep-shipping'];

const topicArn = (lab) => `arn:aws:sns:${lab.region}:${lab.account}:${TOPIC}`;
const queueArn = (lab, q) => `arn:aws:sqs:${lab.region}:${lab.account}:${q}`;
const urlOf = async (lab, q) => (await lab.find('sqs', 'get-queue-url', '--queue-name', q))?.QueueUrl ?? null;

async function subscriptions(lab) {
  const res = await lab.find('sns', 'list-subscriptions-by-topic', '--topic-arn', topicArn(lab));
  return (res?.Subscriptions ?? []).filter((s) => s.SubscriptionArn?.startsWith('arn:'));
}

export async function setup(lab) {
  await lab.call('sns', 'create-topic', '--name', TOPIC, '--tags', lab.tags);
  for (const s of await subscriptions(lab)) await lab.gone('sns', 'unsubscribe', '--subscription-arn', s.SubscriptionArn);
  for (const q of QUEUES) {
    const url = await urlOf(lab, q);
    if (url) await lab.call('sqs', 'set-queue-attributes', '--queue-url', url, '--attributes', { Policy: '' });
    else await lab.call('sqs', 'create-queue', '--queue-name', q, '--tags', { [lab.tagKey]: lab.course });
  }
  lab.log(`Topic ${TOPIC} and queues ${QUEUES.join(', ')} are ready, not connected.`);
}

export async function reset(lab) {
  for (const s of await subscriptions(lab)) await lab.gone('sns', 'unsubscribe', '--subscription-arn', s.SubscriptionArn);
  await lab.gone('sns', 'delete-topic', '--topic-arn', topicArn(lab));
  for (const q of QUEUES) {
    const url = await urlOf(lab, q);
    if (url) await lab.gone('sqs', 'delete-queue', '--queue-url', url);
  }
}

async function rawSubscription(lab, q) {
  const subs = (await subscriptions(lab)).filter((s) => s.Protocol === 'sqs' && s.Endpoint === queueArn(lab, q));
  if (!subs.length) lab.fail(`${q} is not subscribed to ${TOPIC}`, `an sqs subscription for ${queueArn(lab, q)}`);
  const attrs = (await lab.call('sns', 'get-subscription-attributes', '--subscription-arn', subs[0].SubscriptionArn)).Attributes ?? {};
  lab.expect(String(attrs.RawMessageDelivery ?? 'false'), 'true', 'RawMessageDelivery');
}

export const checks = [
  (lab) => rawSubscription(lab, QUEUES[0]),
  (lab) => rawSubscription(lab, QUEUES[1]),
  async (lab) => {
    for (const q of QUEUES) {
      const url = await urlOf(lab, q);
      if (!url) lab.fail(`no queue ${q}`, `the queue ${q} (run Setup)`);
      const attrs = (await lab.call('sqs', 'get-queue-attributes', '--queue-url', url, '--attribute-names', 'Policy')).Attributes ?? {};
      if (!attrs.Policy) lab.fail(`${q} has no queue policy`, `a policy that lets ${TOPIC} send messages`);
      const docs = [attrs.Policy];
      const from = (arn) => lab.policyDecision(docs, 'sqs:SendMessage', queueArn(lab, q), { principal: 'sns.amazonaws.com', context: { 'aws:SourceArn': arn } });
      lab.ok(from(topicArn(lab)) === 'allow', `${q}: SNS may not send from ${TOPIC}`, `sns.amazonaws.com may send when aws:SourceArn is ${topicArn(lab)}`);
      const other = `arn:aws:sns:${lab.region}:${lab.account}:someone-elses-topic`;
      lab.ok(from(other) !== 'allow', `${q}: any topic may send`, `only ${TOPIC}`);
      const anyone = lab.policyDecision(docs, 'sqs:SendMessage', queueArn(lab, q), { principal: 'arn:aws:iam::111122223333:root', context: { 'aws:SourceArn': topicArn(lab) } });
      lab.ok(anyone !== 'allow', `${q}: principals other than SNS may send`, 'only sns.amazonaws.com');
    }
  },
];
