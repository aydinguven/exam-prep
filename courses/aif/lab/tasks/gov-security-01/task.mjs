// gov-security-01: a bucket policy for Bedrock log delivery, and model invocation logging to S3.
// The logging setting is one per Region and account: this task never replaces one it did not make.
const SUFFIX = 'bedrock-logs';
const PREFIX = 'invocations';

async function config(lab) {
  return (await lab.call('bedrock', 'get-model-invocation-logging-configuration')).loggingConfig ?? {};
}

const ours = (c) => {
  const buckets = [c.s3Config?.bucketName, c.cloudWatchConfig?.largeDataDeliveryS3Config?.bucketName].filter(Boolean);
  const group = c.cloudWatchConfig?.logGroupName ?? '';
  return buckets.every((b) => b.startsWith('examprep-')) && (!group || group.startsWith('/examprep/'));
};
const isSet = (c) => Boolean(c.s3Config?.bucketName || c.cloudWatchConfig?.logGroupName);

export async function setup(lab) {
  const c = await config(lab);
  if (isSet(c) && !ours(c)) {
    throw new Error(
      `Model invocation logging is already set up in ${lab.region} (to ${c.s3Config?.bucketName ?? c.cloudWatchConfig?.logGroupName}). ` +
        'This task would replace that setting, so it stops here. Use another lab Region for this task.',
    );
  }
  if (isSet(c)) await lab.call('bedrock', 'delete-model-invocation-logging-configuration');
  const b = await lab.ensureBucket(SUFFIX);
  await lab.gone('s3api', 'delete-bucket-policy', '--bucket', b);
  lab.log(`Bucket ${b} is ready, without a policy; invocation logging is off in ${lab.region}.`);
}

export async function reset(lab) {
  const c = await config(lab);
  if (isSet(c) && ours(c)) await lab.call('bedrock', 'delete-model-invocation-logging-configuration');
  await lab.deleteBucket(lab.bucket(SUFFIX));
}

export const checks = [
  async (lab) => {
    const b = lab.bucket(SUFFIX);
    if (!(await lab.find('s3api', 'head-bucket', '--bucket', b))) lab.fail(`no bucket ${b}`, `the bucket ${b} (run Setup)`);
    const res = await lab.find('s3api', 'get-bucket-policy', '--bucket', b);
    if (!res?.Policy) lab.fail('no bucket policy', 'a policy that lets bedrock.amazonaws.com put log objects');
    const key = `arn:aws:s3:::${b}/${PREFIX}/AWSLogs/${lab.account}/BedrockModelInvocationLogs/2026/12/10/log.json.gz`;
    const as = (account) => ({
      principal: 'bedrock.amazonaws.com',
      context: { 'aws:SourceAccount': account, 'aws:SourceArn': `arn:aws:bedrock:${lab.region}:${account}:*` },
    });
    lab.ok(lab.policyDecision([res.Policy], 's3:PutObject', key, as(lab.account)) === 'allow', 'Bedrock may not write the log objects', `s3:PutObject for bedrock.amazonaws.com on ${PREFIX}/AWSLogs/${lab.account}/...`);
    const other = lab.account === '111122223333' ? '444455556666' : '111122223333';
    lab.ok(lab.policyDecision([res.Policy], 's3:PutObject', key, as(other)) !== 'allow', 'Bedrock may write on behalf of any account', `only when aws:SourceAccount is ${lab.account}`);
  },
  async (lab) => {
    const c = await config(lab);
    lab.expect(c.s3Config?.bucketName ?? 'no S3 delivery', lab.bucket(SUFFIX), 'bucket');
    lab.expect(String(c.s3Config?.keyPrefix ?? '').replace(/\/+$/, ''), PREFIX, 'key prefix');
  },
  async (lab) => {
    const c = await config(lab);
    if (!isSet(c)) lab.fail('invocation logging is off', 'invocation logging to the bucket');
    lab.expect(
      { text: c.textDataDeliveryEnabled === true, image: c.imageDataDeliveryEnabled === true, embedding: c.embeddingDataDeliveryEnabled === true, video: c.videoDataDeliveryEnabled === true },
      { text: true, image: false, embedding: false, video: false },
      'data delivered',
    );
  },
];
