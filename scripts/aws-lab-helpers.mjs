// Helpers that AWS lab tasks reach through the lab object: reading IAM policies and deciding what
// they allow, a small VPC to build in, and a zip file for Lambda code. createLab() in aws-lab.mjs
// adds them to every lab object.
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

// ---- IAM policies -----------------------------------------------------------------------------

const list = (v) => (v === undefined || v === null ? [] : Array.isArray(v) ? v : [v]);

/** A policy document as an object, whether the API gave an object, JSON text or URL-encoded JSON. */
export function policyDoc(raw) {
  if (!raw) return null;
  if (typeof raw === 'object') return raw;
  for (const text of [raw, safeDecode(raw)]) {
    try {
      return JSON.parse(text);
    } catch {
      /* try the next form */
    }
  }
  return null;
}

function safeDecode(s) {
  try {
    return decodeURIComponent(s);
  } catch {
    return s;
  }
}

/** IAM wildcard match: * is any run of characters, ? one character. Case-insensitive when asked (actions). */
export function wildcard(pattern, value, ignoreCase = false) {
  const re = new RegExp(
    `^${String(pattern)
      .split('')
      .map((ch) => (ch === '*' ? '.*' : ch === '?' ? '.' : ch.replace(/[.+^${}()|[\]\\]/g, '\\$&')))
      .join('')}$`,
    ignoreCase ? 'i' : '',
  );
  return re.test(String(value));
}

const OPERATORS = {
  StringEquals: (want, have) => want === have,
  StringLike: (want, have) => wildcard(want, have),
  // In IAM, ArnEquals and ArnLike both take wildcards.
  ArnEquals: (want, have) => wildcard(want, have),
  ArnLike: (want, have) => wildcard(want, have),
  Bool: (want, have) => String(want).toLowerCase() === String(have).toLowerCase(),
};

/**
 * Does a statement's Condition hold in this request context? Keys missing from the context make
 * the condition false, as in IAM. Operators this evaluator does not know make it false too, so an
 * Allow with an unknown condition never counts as allowing.
 */
function conditionHolds(condition, context) {
  for (const [op, pairs] of Object.entries(condition ?? {})) {
    const ifExists = op.endsWith('IfExists');
    const fn = OPERATORS[op.replace(/IfExists$/, '')];
    if (!fn) return false;
    for (const [key, wanted] of Object.entries(pairs ?? {})) {
      const found = Object.entries(context).find(([k]) => k.toLowerCase() === key.toLowerCase());
      if (!found) {
        if (ifExists) continue;
        return false;
      }
      if (!list(wanted).some((w) => fn(String(w), String(found[1])))) return false;
    }
  }
  return true;
}

function statementMatches(st, action, resource, context, principal) {
  const actions = st.Action !== undefined ? list(st.Action).some((a) => wildcard(a, action, true)) : !list(st.NotAction).some((a) => wildcard(a, action, true));
  if (!actions) return false;
  if (st.Resource !== undefined || st.NotResource !== undefined) {
    const res = st.Resource !== undefined ? list(st.Resource).some((r) => wildcard(r, resource)) : !list(st.NotResource).some((r) => wildcard(r, resource));
    if (!res) return false;
  }
  if (principal !== undefined) {
    // Resource policies: the statement must name this principal (a service, an ARN or *).
    const p = st.Principal;
    const names = p === '*' ? ['*'] : [...list(p?.Service), ...list(p?.AWS), ...list(p?.Federated)];
    if (!names.some((n) => n === '*' || n === principal)) return false;
  }
  return conditionHolds(st.Condition, context);
}

/**
 * What a set of policies decides for one request: 'allow', 'deny' (an explicit Deny) or
 * 'implicit' (nothing allows it). Supports Action/NotAction, Resource/NotResource, Principal (with
 * opts.principal, for resource policies) and the common string, ARN and Bool condition operators.
 */
export function policyDecision(docs, action, resource, { context = {}, principal } = {}) {
  let allowed = false;
  for (const doc of docs) {
    for (const st of list(policyDoc(doc)?.Statement)) {
      if (!statementMatches(st, action, resource, context, principal)) continue;
      if (st.Effect === 'Deny') return 'deny';
      if (st.Effect === 'Allow') allowed = true;
    }
  }
  return allowed ? 'allow' : 'implicit';
}

// ---- Lambda code ------------------------------------------------------------------------------

const CRC_TABLE = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});
const crc32 = (buf) => {
  let c = 0xffffffff;
  for (const b of buf) c = CRC_TABLE[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
};

/** A zip archive (stored, not compressed) of { name: text } files, as a Buffer. */
export function zipBuffer(files) {
  const locals = [];
  const centrals = [];
  let offset = 0;
  for (const [name, text] of Object.entries(files)) {
    const data = Buffer.from(text);
    const fname = Buffer.from(name);
    const crc = crc32(data);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0, 6);
    local.writeUInt16LE(0, 8);
    local.writeUInt32LE(0x00210000, 10); // 1980-01-01 00:00
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(fname.length, 26);
    local.writeUInt16LE(0, 28);
    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(0x031e, 4); // made by Unix, so the mode below counts
    central.writeUInt16LE(20, 6);
    central.writeUInt32LE(0x00210000, 12);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(data.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(fname.length, 28);
    central.writeUInt32LE((0o100644 << 16) >>> 0, 38);
    central.writeUInt32LE(offset, 42);
    locals.push(local, fname, data);
    centrals.push(central, fname);
    offset += local.length + fname.length + data.length;
  }
  const centralSize = centrals.reduce((n, b) => n + b.length, 0);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(Object.keys(files).length, 8);
  end.writeUInt16LE(Object.keys(files).length, 10);
  end.writeUInt32LE(centralSize, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([...locals, ...centrals, end]);
}

// ---- Added to every lab object ----------------------------------------------------------------

export function labHelpers(lab) {
  return {
    policyDecision,
    policyDoc,

    /** Every policy document of an IAM role: inline ones and attached managed ones. */
    async rolePolicies(roleName) {
      const docs = [];
      const inline = await lab.call('iam', 'list-role-policies', '--role-name', roleName);
      for (const name of inline.PolicyNames ?? []) {
        const res = await lab.call('iam', 'get-role-policy', '--role-name', roleName, '--policy-name', name);
        docs.push(policyDoc(res.PolicyDocument));
      }
      const attached = await lab.call('iam', 'list-attached-role-policies', '--role-name', roleName);
      const arns = (attached.AttachedPolicies ?? []).map((p) => p.PolicyArn);
      for (const arn of arns) {
        const pol = await lab.find('iam', 'get-policy', '--policy-arn', arn);
        if (!pol) continue;
        const ver = await lab.call('iam', 'get-policy-version', '--policy-arn', arn, '--version-id', pol.Policy.DefaultVersionId);
        docs.push(policyDoc(ver.PolicyVersion?.Document));
      }
      return { docs: docs.filter(Boolean), arns };
    },

    /** The role's trust policy, or null when there is no such role. */
    async trustPolicy(roleName) {
      const res = await lab.find('iam', 'get-role', '--role-name', roleName);
      return res ? policyDoc(res.Role.AssumeRolePolicyDocument) : null;
    },

    /** Writes a zip of { name: text } to a temporary file and returns the fileb:// argument for it. */
    zipArg(files) {
      const dir = mkdtempSync(join(tmpdir(), 'examprep-'));
      const file = join(dir, 'code.zip');
      writeFileSync(file, zipBuffer(files));
      return `fileb://${file}`;
    },

    // ---- IAM and S3 things that need more than one call to delete ----

    async deleteInstanceProfile(name) {
      const p = await lab.find('iam', 'get-instance-profile', '--instance-profile-name', name);
      if (!p) return false;
      for (const r of p.InstanceProfile?.Roles ?? []) {
        await lab.gone('iam', 'remove-role-from-instance-profile', '--instance-profile-name', name, '--role-name', r.RoleName);
      }
      return lab.gone('iam', 'delete-instance-profile', '--instance-profile-name', name);
    },

    /** Deletes a role with its policies; instance profiles that hold it lose it (and are kept). */
    async deleteRole(name) {
      if (!(await lab.find('iam', 'get-role', '--role-name', name))) return false;
      await lab.emptyRole(name);
      const profiles = await lab.call('iam', 'list-instance-profiles-for-role', '--role-name', name);
      for (const p of profiles.InstanceProfiles ?? []) {
        await lab.gone('iam', 'remove-role-from-instance-profile', '--instance-profile-name', p.InstanceProfileName, '--role-name', name);
      }
      return lab.gone('iam', 'delete-role', '--role-name', name);
    },

    /** Detaches every managed policy of a role and deletes its inline ones. */
    async emptyRole(name) {
      const attached = await lab.call('iam', 'list-attached-role-policies', '--role-name', name);
      for (const p of attached.AttachedPolicies ?? []) await lab.gone('iam', 'detach-role-policy', '--role-name', name, '--policy-arn', p.PolicyArn);
      const inline = await lab.call('iam', 'list-role-policies', '--role-name', name);
      for (const p of inline.PolicyNames ?? []) await lab.gone('iam', 'delete-role-policy', '--role-name', name, '--policy-name', p);
    },

    /** Creates a role with this trust policy, or puts an existing one back to it with no permissions. */
    async freshRole(name, trust) {
      if (await lab.find('iam', 'get-role', '--role-name', name)) {
        await lab.emptyRole(name);
        await lab.call('iam', 'update-assume-role-policy', '--role-name', name, '--policy-document', trust);
        return (await lab.call('iam', 'get-role', '--role-name', name)).Role;
      }
      return (await lab.call('iam', 'create-role', '--role-name', name, '--assume-role-policy-document', trust, '--tags', lab.tagArg)).Role;
    },

    /** By ARN, or by name in the lab account. */
    async deletePolicy(arnOrName) {
      const arn = arnOrName.startsWith('arn:') ? arnOrName : `arn:aws:iam::${lab.account}:policy/${arnOrName}`;
      if (!(await lab.find('iam', 'get-policy', '--policy-arn', arn))) return false;
      const ents = await lab.call('iam', 'list-entities-for-policy', '--policy-arn', arn);
      for (const r of ents.PolicyRoles ?? []) await lab.gone('iam', 'detach-role-policy', '--role-name', r.RoleName, '--policy-arn', arn);
      for (const u of ents.PolicyUsers ?? []) await lab.gone('iam', 'detach-user-policy', '--user-name', u.UserName, '--policy-arn', arn);
      for (const g of ents.PolicyGroups ?? []) await lab.gone('iam', 'detach-group-policy', '--group-name', g.GroupName, '--policy-arn', arn);
      const versions = await lab.call('iam', 'list-policy-versions', '--policy-arn', arn);
      for (const v of versions.Versions ?? []) {
        if (!v.IsDefaultVersion) await lab.gone('iam', 'delete-policy-version', '--policy-arn', arn, '--version-id', v.VersionId);
      }
      return lab.gone('iam', 'delete-policy', '--policy-arn', arn);
    },

    /** Creates examprep-<account>-<region>-<suffix> in the lab Region if it is not there; returns its name. */
    async ensureBucket(suffix) {
      const name = lab.bucket(suffix);
      if (await lab.find('s3api', 'head-bucket', '--bucket', name)) return name;
      const where = lab.region === 'us-east-1' ? [] : ['--create-bucket-configuration', `LocationConstraint=${lab.region}`];
      await lab.call('s3api', 'create-bucket', '--bucket', name, ...where);
      await lab.call('s3api', 'put-bucket-tagging', '--bucket', name, '--tagging', { TagSet: lab.tags });
      lab.log(`Created bucket ${name}.`);
      return name;
    },

    /** Deletes a bucket with every object version in it, wherever its Region. */
    async deleteBucket(name) {
      const loc = await lab.find('s3api', 'get-bucket-location', '--bucket', name);
      if (!loc) return false;
      const where = loc.LocationConstraint || 'us-east-1';
      // Every version and delete marker has to go before the bucket can.
      for (;;) {
        const res = await lab.callIn(where, 's3api', 'list-object-versions', '--bucket', name, '--max-items', '1000');
        const objects = [...(res.Versions ?? []), ...(res.DeleteMarkers ?? [])].map((o) => ({ Key: o.Key, VersionId: o.VersionId }));
        if (!objects.length) break;
        await lab.callIn(where, 's3api', 'delete-objects', '--bucket', name, '--delete', { Objects: objects, Quiet: true });
      }
      try {
        await lab.callIn(where, 's3api', 'delete-bucket', '--bucket', name);
      } catch (err) {
        if (!err.notFound) throw err;
      }
      return true;
    },

    // ---- A VPC to build in ----

    /** The VPC named examprep-<suffix> that a task made, or null. */
    async findVpc(suffix) {
      const res = await lab.call('ec2', 'describe-vpcs', '--filters', `Name=tag:Name,Values=${lab.name(suffix)}`, `Name=tag-key,Values=${lab.tagKey}`);
      return res.Vpcs?.[0] ?? null;
    },

    /**
     * Makes (or finds) a tagged VPC with one subnet per entry of `subnets` (each in its own
     * Availability Zone) and a route table of its own. No internet gateway, no NAT: nothing in it
     * costs money. Returns { vpcId, subnetIds, routeTableId }.
     */
    async ensureVpc(suffix, { cidr = '10.20.0.0/16', subnets = [] } = {}) {
      const name = lab.name(suffix);
      const tagSpec = (type, n) => `ResourceType=${type},Tags=[{Key=Name,Value=${n}},{Key=${lab.tagKey},Value=${lab.course}}]`;
      let vpc = await lab.findVpc(suffix);
      if (!vpc) {
        vpc = (await lab.call('ec2', 'create-vpc', '--cidr-block', cidr, '--tag-specifications', tagSpec('vpc', name))).Vpc;
        lab.log(`Created VPC ${name} (${vpc.VpcId}).`);
      }
      const vpcId = vpc.VpcId;
      const zones = (await lab.call('ec2', 'describe-availability-zones', '--filters', 'Name=state,Values=available', 'Name=zone-type,Values=availability-zone')).AvailabilityZones.map((z) => z.ZoneName).sort();
      if (zones.length < subnets.length) throw new Error(`The Region has ${zones.length} Availability Zones; this task needs ${subnets.length}.`);
      const existing = (await lab.call('ec2', 'describe-subnets', '--filters', `Name=vpc-id,Values=${vpcId}`)).Subnets ?? [];
      const subnetIds = [];
      for (const [i, s] of subnets.entries()) {
        const have = existing.find((x) => x.CidrBlock === s.cidr);
        if (have) {
          subnetIds.push(have.SubnetId);
          continue;
        }
        const res = await lab.call('ec2', 'create-subnet', '--vpc-id', vpcId, '--cidr-block', s.cidr, '--availability-zone', zones[i], '--tag-specifications', tagSpec('subnet', lab.name(s.name)));
        subnetIds.push(res.Subnet.SubnetId);
      }
      const rtName = lab.name(`${suffix}-rt`);
      let rt = (await lab.call('ec2', 'describe-route-tables', '--filters', `Name=vpc-id,Values=${vpcId}`, `Name=tag:Name,Values=${rtName}`)).RouteTables?.[0];
      if (!rt) rt = (await lab.call('ec2', 'create-route-table', '--vpc-id', vpcId, '--tag-specifications', tagSpec('route-table', rtName))).RouteTable;
      const associated = new Set((rt.Associations ?? []).map((a) => a.SubnetId));
      for (const id of subnetIds) if (!associated.has(id)) await lab.call('ec2', 'associate-route-table', '--route-table-id', rt.RouteTableId, '--subnet-id', id);
      return { vpcId, subnetIds, routeTableId: rt.RouteTableId };
    },

    /** Deletes a VPC and what is in it that the labs could have made. */
    async deleteVpcById(vpcId) {
      const f = `Name=vpc-id,Values=${vpcId}`;
      const eps = (await lab.call('ec2', 'describe-vpc-endpoints', '--filters', f)).VpcEndpoints ?? [];
      const live = eps.filter((e) => !/^deleted/i.test(e.State ?? ''));
      if (live.length) {
        await lab.gone('ec2', 'delete-vpc-endpoints', '--vpc-endpoint-ids', ...live.map((e) => e.VpcEndpointId));
        await lab.retry(async () => {
          const left = (await lab.call('ec2', 'describe-vpc-endpoints', '--filters', f)).VpcEndpoints ?? [];
          return left.every((e) => /^deleted/i.test(e.State ?? ''));
        }, { seconds: 300, every: 10 });
      }
      const groups = ((await lab.call('ec2', 'describe-security-groups', '--filters', f)).SecurityGroups ?? []).filter((g) => g.GroupName !== 'default');
      for (const g of groups) {
        if (g.IpPermissions?.length) await lab.gone('ec2', 'revoke-security-group-ingress', '--group-id', g.GroupId, '--ip-permissions', g.IpPermissions);
        if (g.IpPermissionsEgress?.length) await lab.gone('ec2', 'revoke-security-group-egress', '--group-id', g.GroupId, '--ip-permissions', g.IpPermissionsEgress);
      }
      for (const g of groups) await lab.retry(() => lab.gone('ec2', 'delete-security-group', '--group-id', g.GroupId).then(() => true), { seconds: 300, every: 15 });
      for (const s of (await lab.call('ec2', 'describe-subnets', '--filters', f)).Subnets ?? []) {
        await lab.retry(() => lab.gone('ec2', 'delete-subnet', '--subnet-id', s.SubnetId).then(() => true), { seconds: 300, every: 15 });
      }
      for (const rt of (await lab.call('ec2', 'describe-route-tables', '--filters', f)).RouteTables ?? []) {
        if ((rt.Associations ?? []).some((a) => a.Main)) continue;
        for (const a of rt.Associations ?? []) await lab.gone('ec2', 'disassociate-route-table', '--association-id', a.RouteTableAssociationId);
        await lab.gone('ec2', 'delete-route-table', '--route-table-id', rt.RouteTableId);
      }
      for (const igw of (await lab.call('ec2', 'describe-internet-gateways', '--filters', `Name=attachment.vpc-id,Values=${vpcId}`)).InternetGateways ?? []) {
        await lab.gone('ec2', 'detach-internet-gateway', '--internet-gateway-id', igw.InternetGatewayId, '--vpc-id', vpcId);
        await lab.gone('ec2', 'delete-internet-gateway', '--internet-gateway-id', igw.InternetGatewayId);
      }
      await lab.retry(() => lab.gone('ec2', 'delete-vpc', '--vpc-id', vpcId).then(() => true), { seconds: 300, every: 15 });
    },

    async deleteVpc(suffix) {
      const vpc = await lab.findVpc(suffix);
      if (vpc) await lab.deleteVpcById(vpc.VpcId);
      return Boolean(vpc);
    },
  };
}
