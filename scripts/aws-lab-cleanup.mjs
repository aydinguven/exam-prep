// Finding and deleting what the AWS labs left in an account.
//
// Every task resets itself, but people stop halfway, change Region, or delete a task's stack by
// hand. The complete cleanup therefore does not trust a record of what was made: it runs every
// task's reset, then looks for anything named "examprep-..." (or in a VPC tagged exam-prep-lab)
// in each service the tasks use, in the order that lets things be deleted, and finally looks
// again and reports what is still there.
import { AwsError, BUDGET_NAME, PREFIX, TAG_KEY, createLab, guardAccount, listAwsTaskIds, loadAwsTask, makeAwsExec } from './aws-lab.mjs';

const P = `${PREFIX}-`;
const starts = (s) => typeof s === 'string' && s.startsWith(P);

/** ids of VPCs the labs created: their stacks tag them. */
async function labVpcIds(lab) {
  const res = await lab.call('ec2', 'describe-vpcs', '--filters', `Name=tag-key,Values=${TAG_KEY}`);
  return (res.Vpcs ?? []).map((v) => v.VpcId);
}

/**
 * One kind of resource: how to list the lab's ones and how to delete one. `global` ones (IAM, S3
 * buckets, budgets) are looked at once, not per Region. The order of this list is the order of
 * deletion.
 */
export const SWEEPERS = [
  {
    id: 'asg',
    label: 'Auto Scaling groups',
    async list(lab) {
      const res = await lab.call('autoscaling', 'describe-auto-scaling-groups');
      return (res.AutoScalingGroups ?? []).filter((g) => starts(g.AutoScalingGroupName)).map((g) => ({ id: g.AutoScalingGroupName, name: g.AutoScalingGroupName }));
    },
    async remove(lab, item) {
      await lab.gone('autoscaling', 'delete-auto-scaling-group', '--auto-scaling-group-name', item.id, '--force-delete');
      await lab.retry(async () => {
        const res = await lab.call('autoscaling', 'describe-auto-scaling-groups', '--auto-scaling-group-names', item.id);
        return (res.AutoScalingGroups ?? []).length === 0;
      }, { seconds: 600, every: 10 });
    },
  },
  {
    id: 'launch-templates',
    label: 'EC2 launch templates',
    async list(lab) {
      const res = await lab.call('ec2', 'describe-launch-templates', '--filters', `Name=launch-template-name,Values=${P}*`);
      return (res.LaunchTemplates ?? []).map((t) => ({ id: t.LaunchTemplateId, name: t.LaunchTemplateName }));
    },
    remove: (lab, item) => lab.gone('ec2', 'delete-launch-template', '--launch-template-id', item.id),
  },
  {
    id: 'lambda',
    label: 'Lambda functions and their triggers',
    async list(lab) {
      const res = await lab.call('lambda', 'list-functions');
      return (res.Functions ?? []).filter((f) => starts(f.FunctionName)).map((f) => ({ id: f.FunctionName, name: f.FunctionName }));
    },
    async remove(lab, item) {
      const maps = await lab.find('lambda', 'list-event-source-mappings', '--function-name', item.id);
      for (const m of maps?.EventSourceMappings ?? []) await lab.gone('lambda', 'delete-event-source-mapping', '--uuid', m.UUID);
      await lab.gone('lambda', 'delete-function', '--function-name', item.id);
    },
  },
  {
    id: 'alarms',
    label: 'CloudWatch alarms',
    async list(lab) {
      const res = await lab.call('cloudwatch', 'describe-alarms', '--alarm-name-prefix', P);
      return [...(res.MetricAlarms ?? []), ...(res.CompositeAlarms ?? [])].map((a) => ({ id: a.AlarmName, name: a.AlarmName }));
    },
    remove: (lab, item) => lab.gone('cloudwatch', 'delete-alarms', '--alarm-names', item.id),
  },
  {
    id: 'bedrock-logging',
    label: 'Amazon Bedrock model invocation logging set up by a lab',
    async list(lab) {
      const res = await lab.find('bedrock', 'get-model-invocation-logging-configuration');
      const cfg = res?.loggingConfig ?? {};
      const group = cfg.cloudWatchConfig?.logGroupName ?? '';
      const bucket = cfg.s3Config?.bucketName ?? '';
      const ours = group.startsWith(`/${PREFIX}/`) || starts(bucket);
      return ours ? [{ id: 'logging', name: `invocation logging to ${group || bucket}` }] : [];
    },
    remove: (lab) => lab.gone('bedrock', 'delete-model-invocation-logging-configuration'),
  },
  {
    id: 'log-groups',
    label: 'CloudWatch Logs log groups',
    async list(lab) {
      const items = [];
      for (const prefix of [`/${PREFIX}/`, `/aws/lambda/${P}`]) {
        const res = await lab.call('logs', 'describe-log-groups', '--log-group-name-prefix', prefix);
        for (const g of res.logGroups ?? []) items.push({ id: g.logGroupName, name: g.logGroupName });
      }
      return items;
    },
    remove: (lab, item) => lab.gone('logs', 'delete-log-group', '--log-group-name', item.id),
  },
  {
    id: 'guardrails',
    label: 'Amazon Bedrock guardrails',
    async list(lab) {
      const res = await lab.call('bedrock', 'list-guardrails');
      return (res.guardrails ?? []).filter((g) => starts(g.name)).map((g) => ({ id: g.id, name: g.name }));
    },
    remove: (lab, item) => lab.gone('bedrock', 'delete-guardrail', '--guardrail-identifier', item.id),
  },
  {
    id: 'prompts',
    label: 'Amazon Bedrock prompts (Prompt Management)',
    async list(lab) {
      const res = await lab.call('bedrock-agent', 'list-prompts');
      return (res.promptSummaries ?? []).filter((p) => starts(p.name) && (!p.version || p.version === 'DRAFT')).map((p) => ({ id: p.id, name: p.name }));
    },
    remove: (lab, item) => lab.gone('bedrock-agent', 'delete-prompt', '--prompt-identifier', item.id),
  },
  {
    id: 'trails',
    label: 'CloudTrail trails',
    async list(lab) {
      const res = await lab.call('cloudtrail', 'describe-trails', '--no-include-shadow-trails');
      return (res.trailList ?? []).filter((t) => starts(t.Name)).map((t) => ({ id: t.TrailARN ?? t.Name, name: t.Name }));
    },
    remove: (lab, item) => lab.gone('cloudtrail', 'delete-trail', '--name', item.id),
  },
  {
    id: 'topics',
    label: 'SNS topics',
    async list(lab) {
      const res = await lab.call('sns', 'list-topics');
      return (res.Topics ?? [])
        .map((t) => t.TopicArn)
        .filter((arn) => starts(arn.split(':').pop()))
        .map((arn) => ({ id: arn, name: arn.split(':').pop() }));
    },
    remove: (lab, item) => lab.gone('sns', 'delete-topic', '--topic-arn', item.id),
  },
  {
    id: 'queues',
    label: 'SQS queues',
    async list(lab) {
      const res = await lab.call('sqs', 'list-queues', '--queue-name-prefix', P);
      return (res.QueueUrls ?? []).map((url) => ({ id: url, name: url.split('/').pop() }));
    },
    remove: (lab, item) => lab.gone('sqs', 'delete-queue', '--queue-url', item.id),
  },
  {
    id: 'tables',
    label: 'DynamoDB tables',
    async list(lab) {
      const res = await lab.call('dynamodb', 'list-tables');
      return (res.TableNames ?? []).filter(starts).map((n) => ({ id: n, name: n }));
    },
    async remove(lab, item) {
      // Deletion protection is part of a task; the cleanup turns it off to be able to delete.
      try {
        await lab.call('dynamodb', 'update-table', '--table-name', item.id, '--no-deletion-protection-enabled');
        await lab.call('dynamodb', 'wait', 'table-exists', '--table-name', item.id);
      } catch (err) {
        if (!(err instanceof AwsError) || !err.notFound) lab.log(`  (could not turn off deletion protection: ${err.message.split('\n')[0]})`);
      }
      await lab.gone('dynamodb', 'delete-table', '--table-name', item.id);
    },
  },
  {
    id: 'vpc-endpoints',
    label: 'VPC endpoints in lab VPCs',
    async list(lab) {
      const vpcs = await labVpcIds(lab);
      if (!vpcs.length) return [];
      const res = await lab.call('ec2', 'describe-vpc-endpoints', '--filters', `Name=vpc-id,Values=${vpcs.join(',')}`);
      return (res.VpcEndpoints ?? [])
        .filter((e) => !['deleted', 'deleting'].includes(String(e.State).toLowerCase()))
        .map((e) => ({ id: e.VpcEndpointId, name: `${e.ServiceName} in ${e.VpcId}` }));
    },
    async remove(lab, item) {
      await lab.gone('ec2', 'delete-vpc-endpoints', '--vpc-endpoint-ids', item.id);
      // An interface endpoint's network interfaces keep its security groups and subnets busy for a while.
      await lab.retry(async () => {
        const res = await lab.find('ec2', 'describe-vpc-endpoints', '--vpc-endpoint-ids', item.id);
        const state = String(res?.VpcEndpoints?.[0]?.State ?? 'deleted').toLowerCase();
        return state === 'deleted' || !res?.VpcEndpoints?.length;
      }, { seconds: 300, every: 10 });
    },
  },
  {
    id: 'security-groups',
    label: 'Security groups named examprep-... or in lab VPCs',
    async list(lab) {
      const vpcs = await labVpcIds(lab);
      const byName = await lab.call('ec2', 'describe-security-groups', '--filters', `Name=group-name,Values=${P}*`);
      const inVpcs = vpcs.length
        ? await lab.call('ec2', 'describe-security-groups', '--filters', `Name=vpc-id,Values=${vpcs.join(',')}`)
        : { SecurityGroups: [] };
      const all = new Map();
      for (const g of [...(byName.SecurityGroups ?? []), ...(inVpcs.SecurityGroups ?? [])]) {
        if (g.GroupName !== 'default') all.set(g.GroupId, { id: g.GroupId, name: `${g.GroupName} (${g.GroupId})` });
      }
      return [...all.values()];
    },
    async removeAll(lab, items) {
      // Groups that refer to each other cannot be deleted one by one: drop their rules first.
      for (const item of items) {
        const res = await lab.find('ec2', 'describe-security-groups', '--group-ids', item.id);
        const g = res?.SecurityGroups?.[0];
        if (!g) continue;
        if (g.IpPermissions?.length) await lab.gone('ec2', 'revoke-security-group-ingress', '--group-id', item.id, '--ip-permissions', g.IpPermissions);
        if (g.IpPermissionsEgress?.length) await lab.gone('ec2', 'revoke-security-group-egress', '--group-id', item.id, '--ip-permissions', g.IpPermissionsEgress);
      }
      for (const item of items) {
        await lab.retry(() => lab.gone('ec2', 'delete-security-group', '--group-id', item.id).then(() => true), { seconds: 300, every: 15 });
      }
    },
  },
  {
    id: 'stacks',
    label: 'CloudFormation stacks',
    async list(lab) {
      const res = await lab.call('cloudformation', 'describe-stacks');
      return (res.Stacks ?? []).filter((s) => starts(s.StackName) && s.StackStatus !== 'DELETE_COMPLETE').map((s) => ({ id: s.StackName, name: `${s.StackName} (${s.StackStatus})` }));
    },
    async remove(lab, item) {
      await lab.gone('cloudformation', 'delete-stack', '--stack-name', item.id);
      await lab.callLong('cloudformation', 'wait', 'stack-delete-complete', '--stack-name', item.id).catch((err) => {
        if (!(err instanceof AwsError) || !err.notFound) throw err;
      });
    },
  },
  {
    id: 'vpcs',
    label: 'VPCs the lab tasks made, with their subnets and route tables',
    async list(lab) {
      const res = await lab.call('ec2', 'describe-vpcs', '--filters', `Name=tag-key,Values=${TAG_KEY}`);
      // A stack's VPC goes with its stack (above); only the ones a task made itself are left here.
      return (res.Vpcs ?? [])
        .filter((v) => !(v.Tags ?? []).some((t) => t.Key === 'aws:cloudformation:stack-name'))
        .map((v) => ({ id: v.VpcId, name: `${(v.Tags ?? []).find((t) => t.Key === 'Name')?.Value ?? 'VPC'} (${v.VpcId})` }));
    },
    remove: (lab, item) => lab.deleteVpcById(item.id),
  },
  {
    id: 'buckets',
    label: 'S3 buckets (all Regions)',
    global: true,
    async list(lab) {
      const res = await lab.call('s3api', 'list-buckets');
      return (res.Buckets ?? []).filter((b) => b.Name.startsWith(`${P}${lab.account}-`)).map((b) => ({ id: b.Name, name: b.Name }));
    },
    remove: (lab, item) => lab.deleteBucket(item.id),
  },
  {
    id: 'iam',
    label: 'IAM roles, instance profiles and policies',
    global: true,
    async list(lab) {
      const items = [];
      const profiles = await lab.call('iam', 'list-instance-profiles');
      for (const p of profiles.InstanceProfiles ?? []) if (starts(p.InstanceProfileName)) items.push({ id: `profile:${p.InstanceProfileName}`, name: `instance profile ${p.InstanceProfileName}` });
      const roles = await lab.call('iam', 'list-roles');
      for (const r of roles.Roles ?? []) if (starts(r.RoleName)) items.push({ id: `role:${r.RoleName}`, name: `role ${r.RoleName}` });
      const policies = await lab.call('iam', 'list-policies', '--scope', 'Local');
      for (const p of policies.Policies ?? []) if (starts(p.PolicyName)) items.push({ id: `policy:${p.Arn}`, name: `policy ${p.PolicyName}` });
      return items;
    },
    async remove(lab, item) {
      const [kind, ref] = [item.id.slice(0, item.id.indexOf(':')), item.id.slice(item.id.indexOf(':') + 1)];
      if (kind === 'profile') await deleteInstanceProfile(lab, ref);
      if (kind === 'role') await deleteRole(lab, ref);
      if (kind === 'policy') await deletePolicy(lab, ref);
    },
  },
  {
    id: 'budget',
    label: 'The lab budget alert',
    global: true,
    optional: 'budget',
    async list(lab) {
      const res = await lab
        .callIn('us-east-1', 'budgets', 'describe-budget', '--account-id', lab.account, '--budget-name', BUDGET_NAME)
        .catch((err) => (err instanceof AwsError && err.notFound ? null : Promise.reject(err)));
      return res?.Budget ? [{ id: BUDGET_NAME, name: BUDGET_NAME }] : [];
    },
    remove: (lab) =>
      lab
        .callIn('us-east-1', 'budgets', 'delete-budget', '--account-id', lab.account, '--budget-name', BUDGET_NAME)
        .catch((err) => (err instanceof AwsError && err.notFound ? null : Promise.reject(err))),
  },
];

// ---- Helpers the tasks use as well -------------------------------------------------------

export const deleteInstanceProfile = (lab, name) => lab.deleteInstanceProfile(name);
export const deleteRole = (lab, name) => lab.deleteRole(name);
/** By ARN, or by name in the lab account. */
export const deletePolicy = (lab, arnOrName) => lab.deletePolicy(arnOrName);

/** Deletes the lab's resources of one kind, by exact name, in the lab Region. */
export async function sweepNamed(lab, sweeperId, names) {
  const sweeper = SWEEPERS.find((s) => s.id === sweeperId);
  const wanted = new Set(names);
  const items = (await sweeper.list(lab)).filter((i) => wanted.has(i.name) || wanted.has(i.id));
  if (sweeper.removeAll) await sweeper.removeAll(lab, items);
  else for (const item of items) await sweeper.remove(lab, item);
  return items.length;
}

// ---- Scan and cleanup ----------------------------------------------------------------------

/** Lists what the labs left, per Region and kind. Changes nothing. */
export async function scanAws(course, settings, regions, log, { exec, signal, includeBudget = true } = {}) {
  const run = exec ?? makeAwsExec({ signal });
  const found = [];
  const problems = [];
  for (const [ri, region] of regions.entries()) {
    const lab = createLab({ course, settings: { ...settings, region }, exec: run, log });
    if (ri === 0) await guardAccount(lab);
    for (const s of SWEEPERS) {
      if (s.global && ri > 0) continue;
      if (s.optional === 'budget' && !includeBudget) continue;
      try {
        const items = await s.list(lab);
        for (const item of items) found.push({ region: s.global ? 'global' : region, kind: s.id, label: s.label, id: item.id, name: item.name });
      } catch (err) {
        // A service that is not offered in a Region, or not allowed: say so and go on.
        problems.push({ region, kind: s.id, label: s.label, error: String(err.message).split('\n')[0] });
      }
    }
    // Anything else carrying the lab tag (made by a stack, or tagged by hand).
    try {
      const res = await lab.call('resourcegroupstaggingapi', 'get-resources', '--tag-filters', `Key=${TAG_KEY}`);
      for (const r of res.ResourceTagMappingList ?? []) {
        if (!found.some((f) => r.ResourceARN.includes(f.id) || r.ResourceARN.endsWith(`/${f.id}`) || r.ResourceARN.endsWith(`:${f.id}`))) {
          found.push({ region, kind: 'tagged', label: `Tagged ${TAG_KEY}`, id: r.ResourceARN, name: r.ResourceARN });
        }
      }
    } catch (err) {
      problems.push({ region, kind: 'tagged', label: 'Tagged resources', error: String(err.message).split('\n')[0] });
    }
  }
  return { found, problems };
}

/** One line per finding, readable in the log; the app reads the JSON line at the end. */
export function formatScan({ found, problems }) {
  const lines = [];
  if (!found.length) lines.push('Nothing from the labs was found.');
  for (const f of found) lines.push(`  ${f.region.padEnd(14)} ${f.label}: ${f.name}`);
  for (const p of problems) lines.push(`  ${p.region.padEnd(14)} could not look at ${p.label}: ${p.error}`);
  return lines.join('\n') + '\n';
}

export const SCAN_TAG = 'EXAMPREP-SCAN';
export const scanLine = (scan) => `${SCAN_TAG} ${Buffer.from(JSON.stringify(scan)).toString('base64')}\n`;

/**
 * The complete cleanup: every task's reset in every Region given, then a sweep of whatever the
 * scan still finds, then a last scan. Keeps going after an error and reports all of them.
 */
export async function cleanupAws(courses, settings, regions, log, { exec, signal, includeBudget = false } = {}) {
  const run = exec ?? makeAwsExec({ signal });
  const errors = [];
  const course = courses[0];
  const first = createLab({ course, settings: { ...settings, region: regions[0] }, exec: run, log });
  await guardAccount(first);

  for (const region of regions) {
    log(`\n== ${region}: resetting every task ==\n`);
    for (const c of courses) {
      for (const id of listAwsTaskIds(c)) {
        if (signal?.aborted) throw new Error('Stopped.');
        try {
          const task = await loadAwsTask(c, id);
          const lab = createLab({ course: c, task, settings: { ...settings, region }, exec: run, log });
          log(`${c.id} ${id}\n`);
          await task.module.reset(lab);
        } catch (err) {
          errors.push(`${region} ${id}: ${String(err.message).split('\n')[0]}`);
          log(`  ${String(err.message).split('\n')[0]}\n`);
        }
      }
    }
    log(`\n== ${region}: deleting anything named ${P}... that is left ==\n`);
    const lab = createLab({ course, settings: { ...settings, region }, exec: run, log });
    for (const s of SWEEPERS) {
      if (s.global && region !== regions[0]) continue;
      if (s.optional === 'budget' && !includeBudget) continue;
      if (signal?.aborted) throw new Error('Stopped.');
      let items = [];
      try {
        items = await s.list(lab);
      } catch (err) {
        log(`  could not look at ${s.label}: ${String(err.message).split('\n')[0]}\n`);
        continue;
      }
      if (!items.length) continue;
      log(`${s.label}: ${items.map((i) => i.name).join(', ')}\n`);
      try {
        if (s.removeAll) await s.removeAll(lab, items);
        else for (const item of items) await s.remove(lab, item);
      } catch (err) {
        errors.push(`${region} ${s.label}: ${String(err.message).split('\n')[0]}`);
        log(`  ${String(err.message).split('\n')[0]}\n`);
      }
    }
  }
  log('\n== Looking again ==\n');
  const scan = await scanAws(course, settings, regions, log, { exec: run, signal, includeBudget });
  return { scan, errors };
}

/** Creates or replaces the lab's monthly cost budget with e-mail alerts. */
export async function putBudget(course, settings, { email, limit }, log, { exec, signal } = {}) {
  const lab = createLab({ course, settings, exec: exec ?? makeAwsExec({ signal }), log });
  await guardAccount(lab);
  const amount = String(Number(limit).toFixed(2));
  const budget = {
    BudgetName: BUDGET_NAME,
    BudgetLimit: { Amount: amount, Unit: 'USD' },
    TimeUnit: 'MONTHLY',
    BudgetType: 'COST',
  };
  const notify = (type, threshold) => ({
    Notification: { NotificationType: type, ComparisonOperator: 'GREATER_THAN', Threshold: threshold, ThresholdType: 'PERCENTAGE' },
    Subscribers: [{ SubscriptionType: 'EMAIL', Address: email }],
  });
  // Budgets is a global service with its endpoint in us-east-1.
  const exists = await lab
    .callIn('us-east-1', 'budgets', 'describe-budget', '--account-id', lab.account, '--budget-name', BUDGET_NAME)
    .catch((err) => (err instanceof AwsError && err.notFound ? null : Promise.reject(err)));
  if (exists) {
    log(`Replacing the budget ${BUDGET_NAME} ...\n`);
    await lab.callIn('us-east-1', 'budgets', 'delete-budget', '--account-id', lab.account, '--budget-name', BUDGET_NAME);
  } else log(`Creating the budget ${BUDGET_NAME} ...\n`);
  await lab.callIn('us-east-1', 'budgets', 'create-budget', '--account-id', lab.account, '--budget', budget, '--notifications-with-subscribers', [
    notify('ACTUAL', 50),
    notify('ACTUAL', 100),
    notify('FORECASTED', 100),
  ]);
  log(`Done: e-mails to ${email} when the month's costs pass $${amount} x 50% or 100%, or are forecast to pass 100%.\n`);
}

export const validEmail = (e) => typeof e === 'string' && e.length <= 254 && /^[^\s@"'<>]+@[^\s@"'<>]+\.[^\s@"'<>]+$/.test(e.trim());
