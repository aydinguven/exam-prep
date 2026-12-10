// res-scaling-01: an ASG over two subnets from a launch template, with target tracking at 50% CPU.
// Desired capacity stays 0, so nothing runs and nothing is billed.
const VPC = 'web';
const ASG = 'examprep-web-asg';
const TEMPLATE = 'examprep-web';
const AMI_PARAM = '/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64';

async function deleteGroup(lab) {
  const res = await lab.call('autoscaling', 'describe-auto-scaling-groups', '--auto-scaling-group-names', ASG);
  if (!(res.AutoScalingGroups ?? []).length) return;
  await lab.gone('autoscaling', 'delete-auto-scaling-group', '--auto-scaling-group-name', ASG, '--force-delete');
  await lab.retry(async () => {
    const r = await lab.call('autoscaling', 'describe-auto-scaling-groups', '--auto-scaling-group-names', ASG);
    return (r.AutoScalingGroups ?? []).length === 0;
  }, { seconds: 600, every: 10 });
}

export async function setup(lab) {
  await deleteGroup(lab);
  await lab.ensureVpc(VPC, {
    cidr: '10.40.0.0/16',
    subnets: [
      { cidr: '10.40.1.0/24', name: 'web-a' },
      { cidr: '10.40.2.0/24', name: 'web-b' },
    ],
  });
  const have = await lab.find('ec2', 'describe-launch-templates', '--launch-template-names', TEMPLATE);
  if (!have?.LaunchTemplates?.length) {
    const ami = (await lab.call('ssm', 'get-parameter', '--name', AMI_PARAM)).Parameter.Value;
    await lab.call('ec2', 'create-launch-template', '--launch-template-name', TEMPLATE,
      '--launch-template-data', { ImageId: ami, InstanceType: 't3.micro' },
      '--tag-specifications', `ResourceType=launch-template,Tags=[{Key=${lab.tagKey},Value=${lab.course}}]`);
  }
  lab.log(`VPC examprep-${VPC}, its two subnets and launch template ${TEMPLATE} are ready; no Auto Scaling group.`);
}

export async function reset(lab) {
  await deleteGroup(lab);
  await lab.gone('ec2', 'delete-launch-template', '--launch-template-name', TEMPLATE);
  await lab.deleteVpc(VPC);
}

async function group(lab) {
  const res = await lab.call('autoscaling', 'describe-auto-scaling-groups', '--auto-scaling-group-names', ASG);
  const g = res.AutoScalingGroups?.[0];
  if (!g) lab.fail(`no Auto Scaling group ${ASG}`, `the group ${ASG}`);
  return g;
}

export const checks = [
  async (lab) => {
    const g = await group(lab);
    const lt = g.LaunchTemplate ?? g.MixedInstancesPolicy?.LaunchTemplate?.LaunchTemplateSpecification;
    lab.expect(lt?.LaunchTemplateName ?? 'no launch template', TEMPLATE, 'launch template');
    const vpc = await lab.findVpc(VPC);
    if (!vpc) lab.fail(`no VPC examprep-${VPC}`, 'the VPC from Setup');
    const subnets = (await lab.call('ec2', 'describe-subnets', '--filters', `Name=vpc-id,Values=${vpc.VpcId}`)).Subnets ?? [];
    const used = String(g.VPCZoneIdentifier ?? '').split(',').filter(Boolean);
    const zones = new Set(subnets.filter((s) => used.includes(s.SubnetId)).map((s) => s.AvailabilityZone));
    lab.ok(zones.size >= 2, `subnets ${used.join(', ') || 'none'} of examprep-${VPC}, in ${zones.size} Availability Zone(s)`, `subnets of examprep-${VPC} in 2 Availability Zones`);
  },
  async (lab) => {
    const g = await group(lab);
    lab.expect([g.MinSize, g.MaxSize, g.DesiredCapacity], [0, 4, 0], 'min, max, desired');
  },
  async (lab) => {
    await group(lab);
    const res = await lab.call('autoscaling', 'describe-policies', '--auto-scaling-group-name', ASG);
    const tt = (res.ScalingPolicies ?? []).filter((p) => p.PolicyType === 'TargetTrackingScaling');
    if (!tt.length) lab.fail('no target tracking policy', 'TargetTrackingScaling on ASGAverageCPUUtilization, target 50');
    const ok = tt.find((p) => p.TargetTrackingConfiguration?.PredefinedMetricSpecification?.PredefinedMetricType === 'ASGAverageCPUUtilization');
    if (!ok) lab.fail(`target tracking on ${tt.map((p) => p.TargetTrackingConfiguration?.PredefinedMetricSpecification?.PredefinedMetricType ?? 'a custom metric').join(', ')}`, 'ASGAverageCPUUtilization');
    lab.expect(Number(ok.TargetTrackingConfiguration.TargetValue), 50, 'TargetValue');
  },
];
