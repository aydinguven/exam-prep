// perf-database-01: on-demand capacity, PITR, TTL and deletion protection on one table.
const TABLE = 'examprep-sessions';

async function describe(lab) {
  return (await lab.find('dynamodb', 'describe-table', '--table-name', TABLE))?.Table ?? null;
}

async function waitActive(lab) {
  await lab.retry(async () => (await describe(lab))?.TableStatus === 'ACTIVE', { seconds: 300, every: 5 });
}

async function deleteTable(lab) {
  const t = await describe(lab);
  if (!t) return;
  await waitActive(lab);
  if (t.DeletionProtectionEnabled) await lab.call('dynamodb', 'update-table', '--table-name', TABLE, '--no-deletion-protection-enabled');
  await lab.gone('dynamodb', 'delete-table', '--table-name', TABLE);
  await lab.retry(async () => !(await describe(lab)), { seconds: 300, every: 5 });
}

export async function setup(lab) {
  // Settings like on-demand mode and PITR are quicker to undo by starting over.
  await deleteTable(lab);
  await lab.call('dynamodb', 'create-table', '--table-name', TABLE,
    '--attribute-definitions', 'AttributeName=sessionId,AttributeType=S',
    '--key-schema', 'AttributeName=sessionId,KeyType=HASH',
    '--billing-mode', 'PROVISIONED', '--provisioned-throughput', 'ReadCapacityUnits=1,WriteCapacityUnits=1',
    '--tags', lab.tags);
  await waitActive(lab);
  lab.log(`Table ${TABLE} is ready with provisioned capacity (1 read, 1 write unit).`);
}

export async function reset(lab) {
  await deleteTable(lab);
}

async function table(lab) {
  const t = await describe(lab);
  if (!t) lab.fail(`no table ${TABLE}`, `the table ${TABLE} (run Setup)`);
  return t;
}

export const checks = [
  async (lab) => {
    const t = await table(lab);
    lab.expect(t.BillingModeSummary?.BillingMode ?? 'PROVISIONED', 'PAY_PER_REQUEST', 'billing mode');
  },
  async (lab) => {
    await table(lab);
    const res = await lab.call('dynamodb', 'describe-continuous-backups', '--table-name', TABLE);
    lab.expect(res.ContinuousBackupsDescription?.PointInTimeRecoveryDescription?.PointInTimeRecoveryStatus ?? 'DISABLED', 'ENABLED', 'point-in-time recovery');
  },
  async (lab) => {
    await table(lab);
    const ttl = (await lab.call('dynamodb', 'describe-time-to-live', '--table-name', TABLE)).TimeToLiveDescription ?? {};
    lab.ok(['ENABLED', 'ENABLING'].includes(ttl.TimeToLiveStatus), `TTL ${ttl.TimeToLiveStatus ?? 'DISABLED'}`, 'TTL ENABLED');
    lab.expect(ttl.AttributeName, 'expiresAt', 'TTL attribute');
  },
  async (lab) => {
    const t = await table(lab);
    lab.expect(t.DeletionProtectionEnabled === true, true, 'DeletionProtectionEnabled');
  },
];
