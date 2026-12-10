// sec-vpc-01: web, app and db security groups chained by group references, in a VPC the setup makes.
const VPC = 'tiers';
const GROUPS = ['examprep-web', 'examprep-app', 'examprep-db'];

async function groups(lab, vpcId) {
  const res = await lab.call('ec2', 'describe-security-groups', '--filters', `Name=vpc-id,Values=${vpcId}`, `Name=group-name,Values=${GROUPS.join(',')}`);
  return Object.fromEntries((res.SecurityGroups ?? []).map((g) => [g.GroupName, g]));
}

async function removeGroups(lab, vpcId) {
  const found = Object.values(await groups(lab, vpcId));
  for (const g of found) if (g.IpPermissions?.length) await lab.gone('ec2', 'revoke-security-group-ingress', '--group-id', g.GroupId, '--ip-permissions', g.IpPermissions);
  for (const g of found) await lab.gone('ec2', 'delete-security-group', '--group-id', g.GroupId);
}

export async function setup(lab) {
  const { vpcId } = await lab.ensureVpc(VPC, { cidr: '10.20.0.0/16' });
  await removeGroups(lab, vpcId);
  lab.log(`VPC examprep-${VPC} (${vpcId}) is ready, without the three security groups.`);
}

export async function reset(lab) {
  await lab.deleteVpc(VPC);
}

/** The inbound rules of a group, one entry per port range and source. */
function rules(g) {
  const out = [];
  for (const p of g.IpPermissions ?? []) {
    const ports = p.IpProtocol === '-1' ? 'all traffic' : `${p.IpProtocol} ${p.FromPort === p.ToPort ? p.FromPort : `${p.FromPort}-${p.ToPort}`}`;
    for (const r of p.IpRanges ?? []) out.push({ ports, from: r.CidrIp });
    for (const r of p.Ipv6Ranges ?? []) out.push({ ports, from: r.CidrIpv6 });
    for (const r of p.UserIdGroupPairs ?? []) out.push({ ports, from: r.GroupId });
    for (const r of p.PrefixListIds ?? []) out.push({ ports, from: r.PrefixListId });
  }
  return out;
}

async function look(lab, name) {
  const vpc = await lab.findVpc(VPC);
  if (!vpc) lab.fail(`no VPC examprep-${VPC}`, 'the VPC from Setup');
  const all = await groups(lab, vpc.VpcId);
  if (!all[name]) lab.fail(`no security group ${name} in VPC examprep-${VPC}`, `${name} in that VPC`);
  return { all, rules: rules(all[name]) };
}

function only(lab, rs, ports, from, fromLabel) {
  const text = (r) => `${r.ports} from ${r.from}`;
  lab.ok(rs.length > 0, 'no inbound rules', `${ports} from ${fromLabel}`);
  const wrong = rs.filter((r) => r.ports !== ports || r.from !== from);
  lab.ok(!wrong.length, rs.map(text).join('; '), `only ${ports} from ${fromLabel}`);
}

export const checks = [
  async (lab) => {
    const { rules: rs } = await look(lab, 'examprep-web');
    only(lab, rs, 'tcp 443', '0.0.0.0/0', '0.0.0.0/0');
  },
  async (lab) => {
    const { all, rules: rs } = await look(lab, 'examprep-app');
    if (!all['examprep-web']) lab.fail('no security group examprep-web', 'examprep-web as the source');
    only(lab, rs, 'tcp 8080', all['examprep-web'].GroupId, `examprep-web (${all['examprep-web'].GroupId})`);
  },
  async (lab) => {
    const { all, rules: rs } = await look(lab, 'examprep-db');
    if (!all['examprep-app']) lab.fail('no security group examprep-app', 'examprep-app as the source');
    only(lab, rs, 'tcp 5432', all['examprep-app'].GroupId, `examprep-app (${all['examprep-app'].GroupId})`);
  },
];
