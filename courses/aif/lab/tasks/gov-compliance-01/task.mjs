// gov-compliance-01: a multi-Region trail with log file validation, logging to a prepared bucket.
const TRAIL = 'examprep-trail';
const SUFFIX = 'trail';

export async function setup(lab) {
  if (await lab.find('cloudtrail', 'get-trail', '--name', TRAIL)) await lab.gone('cloudtrail', 'delete-trail', '--name', TRAIL);
  const b = await lab.ensureBucket(SUFFIX);
  const trailArn = `arn:aws:cloudtrail:${lab.region}:${lab.account}:trail/${TRAIL}`;
  await lab.call('s3api', 'put-bucket-policy', '--bucket', b, '--policy', {
    Version: '2012-10-17',
    Statement: [
      {
        Sid: 'AWSCloudTrailAclCheck20150319',
        Effect: 'Allow',
        Principal: { Service: 'cloudtrail.amazonaws.com' },
        Action: 's3:GetBucketAcl',
        Resource: `arn:aws:s3:::${b}`,
        Condition: { StringEquals: { 'aws:SourceArn': trailArn } },
      },
      {
        Sid: 'AWSCloudTrailWrite20150319',
        Effect: 'Allow',
        Principal: { Service: 'cloudtrail.amazonaws.com' },
        Action: 's3:PutObject',
        Resource: `arn:aws:s3:::${b}/AWSLogs/${lab.account}/*`,
        Condition: { StringEquals: { 's3:x-amz-acl': 'bucket-owner-full-control', 'aws:SourceArn': trailArn } },
      },
    ],
  });
  lab.log(`Bucket ${b} is ready for trail ${TRAIL}; there is no trail yet.`);
}

export async function reset(lab) {
  if (await lab.find('cloudtrail', 'get-trail', '--name', TRAIL)) await lab.gone('cloudtrail', 'delete-trail', '--name', TRAIL);
  await lab.deleteBucket(lab.bucket(SUFFIX));
}

async function trail(lab) {
  const res = await lab.find('cloudtrail', 'get-trail', '--name', TRAIL);
  if (!res?.Trail) lab.fail(`no trail ${TRAIL} in ${lab.region}`, `the trail ${TRAIL}`);
  return res.Trail;
}

export const checks = [
  async (lab) => {
    const t = await trail(lab);
    lab.expect(t.S3BucketName, lab.bucket(SUFFIX), 'S3 bucket');
  },
  async (lab) => {
    const t = await trail(lab);
    lab.expect(t.IsMultiRegionTrail === true, true, 'IsMultiRegionTrail');
  },
  async (lab) => {
    const t = await trail(lab);
    lab.expect(t.LogFileValidationEnabled === true, true, 'LogFileValidationEnabled');
  },
  async (lab) => {
    await trail(lab);
    const s = await lab.call('cloudtrail', 'get-trail-status', '--name', TRAIL);
    lab.expect(s.IsLogging === true, true, 'IsLogging');
  },
];
