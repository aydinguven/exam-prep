// sec-iam-01: fix a role's trust policy, give it least-privilege read access to one bucket, and
// wrap it in an instance profile. The permissions are judged by evaluating the role's policies.
const ROLE = 'examprep-reports-reader';
const WRONG_TRUST = {
  Version: '2012-10-17',
  Statement: [{ Effect: 'Allow', Principal: { Service: 'lambda.amazonaws.com' }, Action: 'sts:AssumeRole' }],
};

export async function setup(lab) {
  await lab.ensureBucket('reports');
  await lab.deleteInstanceProfile(ROLE);
  await lab.freshRole(ROLE, WRONG_TRUST);
  lab.log(`Role ${ROLE} has the starting trust policy and no permissions.`);
}

export async function reset(lab) {
  await lab.deleteInstanceProfile(ROLE);
  await lab.deleteRole(ROLE);
  await lab.deleteBucket(lab.bucket('reports'));
}

async function policies(lab) {
  if (!(await lab.find('iam', 'get-role', '--role-name', ROLE))) lab.fail(`no role ${ROLE}`, `the role ${ROLE} (run Setup)`);
  return (await lab.rolePolicies(ROLE)).docs;
}

const can = (lab, docs, action, resource) => lab.policyDecision(docs, action, resource) === 'allow';

export const checks = [
  async (lab) => {
    const trust = await lab.trustPolicy(ROLE);
    if (!trust) lab.fail(`no role ${ROLE}`, `the role ${ROLE} (run Setup)`);
    const who = (service) => lab.policyDecision([trust], 'sts:AssumeRole', '*', { principal: service }) === 'allow';
    lab.ok(who('ec2.amazonaws.com'), 'EC2 cannot assume the role', 'ec2.amazonaws.com allowed to sts:AssumeRole');
    for (const other of ['lambda.amazonaws.com', 'ecs-tasks.amazonaws.com', '*']) {
      lab.ok(!who(other), `${other === '*' ? 'anyone' : other} can assume the role too`, 'only ec2.amazonaws.com');
    }
  },
  async (lab) => {
    const docs = await policies(lab);
    const bucket = `arn:aws:s3:::${lab.bucket('reports')}`;
    lab.ok(can(lab, docs, 's3:ListBucket', bucket), `s3:ListBucket on ${bucket} is not allowed`, 's3:ListBucket allowed on the bucket');
    lab.ok(can(lab, docs, 's3:GetObject', `${bucket}/2026/q4.csv`), `s3:GetObject on ${bucket}/* is not allowed`, 's3:GetObject allowed on the objects');
  },
  async (lab) => {
    const docs = await policies(lab);
    const bucket = `arn:aws:s3:::${lab.bucket('reports')}`;
    for (const [action, resource] of [
      ['s3:PutObject', `${bucket}/new.csv`],
      ['s3:DeleteObject', `${bucket}/2026/q4.csv`],
      ['s3:PutBucketPolicy', bucket],
      ['s3:GetObject', 'arn:aws:s3:::some-other-bucket/secret.txt'],
      ['s3:ListBucket', 'arn:aws:s3:::some-other-bucket'],
    ]) {
      lab.ok(!can(lab, docs, action, resource), `${action} on ${resource} is allowed`, `${action} not allowed there`);
    }
  },
  async (lab) => {
    const p = await lab.find('iam', 'get-instance-profile', '--instance-profile-name', ROLE);
    if (!p) lab.fail(`no instance profile ${ROLE}`, `instance profile ${ROLE} holding role ${ROLE}`);
    lab.expect((p.InstanceProfile.Roles ?? []).map((r) => r.RoleName), [ROLE], 'roles in the instance profile');
  },
];
