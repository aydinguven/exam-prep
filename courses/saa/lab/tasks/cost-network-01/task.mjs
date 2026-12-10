// cost-network-01: an S3 gateway endpoint on a route table, with an endpoint policy for own buckets.
const VPC = 'private';

async function endpoints(lab, vpcId) {
  const res = await lab.call('ec2', 'describe-vpc-endpoints', '--filters', `Name=vpc-id,Values=${vpcId}`);
  return (res.VpcEndpoints ?? []).filter((e) => !/^delet/i.test(e.State ?? ''));
}

export async function setup(lab) {
  const { vpcId } = await lab.ensureVpc(VPC, {
    cidr: '10.30.0.0/16',
    subnets: [
      { cidr: '10.30.1.0/24', name: 'private-a' },
      { cidr: '10.30.2.0/24', name: 'private-b' },
    ],
  });
  const eps = await endpoints(lab, vpcId);
  if (eps.length) await lab.call('ec2', 'delete-vpc-endpoints', '--vpc-endpoint-ids', ...eps.map((e) => e.VpcEndpointId));
  lab.log(`VPC examprep-${VPC} (${vpcId}) is ready, without endpoints.`);
}

export async function reset(lab) {
  await lab.deleteVpc(VPC);
}

async function s3Endpoint(lab) {
  const vpc = await lab.findVpc(VPC);
  if (!vpc) lab.fail(`no VPC examprep-${VPC}`, 'the VPC from Setup');
  const eps = await endpoints(lab, vpc.VpcId);
  const service = `com.amazonaws.${lab.region}.s3`;
  const ep = eps.find((e) => e.ServiceName === service && e.VpcEndpointType === 'Gateway');
  if (!ep) {
    const seen = eps.map((e) => `${e.VpcEndpointType} ${e.ServiceName}`).join(', ') || 'no endpoints';
    lab.fail(seen, `a Gateway endpoint for ${service}`);
  }
  return ep;
}

export const checks = [
  async (lab) => {
    await s3Endpoint(lab);
  },
  async (lab) => {
    const ep = await s3Endpoint(lab);
    const rt = (await lab.call('ec2', 'describe-route-tables', '--filters', `Name=tag:Name,Values=examprep-${VPC}-rt`)).RouteTables?.[0];
    if (!rt) lab.fail('no route table examprep-private-rt', 'the route table from Setup');
    lab.ok((ep.RouteTableIds ?? []).includes(rt.RouteTableId), `attached to ${(ep.RouteTableIds ?? []).join(', ') || 'no route table'}`, `attached to ${rt.RouteTableId}`);
  },
  async (lab) => {
    const ep = await s3Endpoint(lab);
    const docs = [ep.PolicyDocument];
    const own = `arn:aws:s3:::examprep-${lab.account}-${lab.region}-data`;
    const asAnyone = { principal: '*' };
    lab.ok(lab.policyDecision(docs, 's3:GetObject', `${own}/file`, asAnyone) === 'allow', `s3:GetObject on ${own}/file not allowed`, 'own examprep buckets allowed');
    lab.ok(lab.policyDecision(docs, 's3:ListBucket', own, asAnyone) === 'allow', `s3:ListBucket on ${own} not allowed`, 'own examprep buckets allowed');
    for (const other of ['arn:aws:s3:::someone-elses-bucket/file', `arn:aws:s3:::examprep-${lab.account === '111122223333' ? '444455556666' : '111122223333'}-${lab.region}-data/file`]) {
      lab.ok(lab.policyDecision(docs, 's3:PutObject', other, asAnyone) !== 'allow', `s3:PutObject on ${other} is allowed`, 'other buckets not allowed');
    }
  },
];
