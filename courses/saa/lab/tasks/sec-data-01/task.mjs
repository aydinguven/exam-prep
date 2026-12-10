// sec-data-01: Block Public Access, versioning, SSE-KMS default encryption and a TLS-only bucket
// policy on one bucket. Setup puts the bucket back to weaker settings every time.
const SUFFIX = 'customer-files';

export async function setup(lab) {
  const b = await lab.ensureBucket(SUFFIX);
  await lab.gone('s3api', 'delete-bucket-policy', '--bucket', b);
  // Everything off but BlockPublicPolicy: the bucket is still not public, but the settings are wrong.
  await lab.call('s3api', 'put-public-access-block', '--bucket', b, '--public-access-block-configuration', 'BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=true,RestrictPublicBuckets=false');
  const v = await lab.call('s3api', 'get-bucket-versioning', '--bucket', b);
  if (v.Status === 'Enabled') await lab.call('s3api', 'put-bucket-versioning', '--bucket', b, '--versioning-configuration', 'Status=Suspended');
  await lab.call('s3api', 'put-bucket-encryption', '--bucket', b, '--server-side-encryption-configuration', { Rules: [{ ApplyServerSideEncryptionByDefault: { SSEAlgorithm: 'AES256' }, BucketKeyEnabled: false }] });
  lab.log(`Bucket ${b} has its starting settings.`);
}

export async function reset(lab) {
  await lab.deleteBucket(lab.bucket(SUFFIX));
}

async function bucket(lab) {
  const b = lab.bucket(SUFFIX);
  if (!(await lab.find('s3api', 'head-bucket', '--bucket', b))) lab.fail(`no bucket ${b}`, `the bucket ${b} (run Setup)`);
  return b;
}

export const checks = [
  async (lab) => {
    const b = await bucket(lab);
    const res = await lab.find('s3api', 'get-public-access-block', '--bucket', b);
    const c = res?.PublicAccessBlockConfiguration ?? {};
    const off = ['BlockPublicAcls', 'IgnorePublicAcls', 'BlockPublicPolicy', 'RestrictPublicBuckets'].filter((k) => c[k] !== true);
    lab.ok(!off.length, `off: ${off.join(', ')}`, 'all four settings on');
  },
  async (lab) => {
    const b = await bucket(lab);
    const v = await lab.call('s3api', 'get-bucket-versioning', '--bucket', b);
    lab.expect(v.Status ?? 'never enabled', 'Enabled', 'versioning');
  },
  async (lab) => {
    const b = await bucket(lab);
    const res = await lab.find('s3api', 'get-bucket-encryption', '--bucket', b);
    const rule = res?.ServerSideEncryptionConfiguration?.Rules?.[0] ?? {};
    const sse = rule.ApplyServerSideEncryptionByDefault ?? {};
    lab.expect(sse.SSEAlgorithm, 'aws:kms', 'SSEAlgorithm');
    const key = sse.KMSMasterKeyID ?? '';
    lab.ok(!key || /alias\/aws\/s3$/.test(key), `KMS key ${key}`, 'the AWS managed key aws/s3 (no key ID, or alias/aws/s3)');
    lab.expect(rule.BucketKeyEnabled === true, true, 'BucketKeyEnabled');
  },
  async (lab) => {
    const b = await bucket(lab);
    const res = await lab.find('s3api', 'get-bucket-policy', '--bucket', b);
    if (!res?.Policy) lab.fail('no bucket policy', 'a policy that denies requests without TLS');
    const docs = [res.Policy];
    const insecure = { context: { 'aws:SecureTransport': 'false' }, principal: '*' };
    const secure = { context: { 'aws:SecureTransport': 'true' }, principal: '*' };
    for (const [action, resource] of [
      ['s3:GetObject', `arn:aws:s3:::${b}/contract.pdf`],
      ['s3:PutObject', `arn:aws:s3:::${b}/contract.pdf`],
      ['s3:ListBucket', `arn:aws:s3:::${b}`],
    ]) {
      lab.ok(lab.policyDecision(docs, action, resource, insecure) === 'deny', `${action} on ${resource} over plain HTTP is not denied`, 'denied without TLS');
      lab.ok(lab.policyDecision(docs, action, resource, secure) !== 'deny', `${action} on ${resource} is denied even over TLS`, 'only requests without TLS denied');
    }
  },
];
