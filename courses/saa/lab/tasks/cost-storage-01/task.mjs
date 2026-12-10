// cost-storage-01: one bucket, lifecycle rules for transitions, expiration, noncurrent versions and
// incomplete uploads. Any set of enabled whole-bucket rules that does all of it passes.
const SUFFIX = 'app-logs';

export async function setup(lab) {
  const b = await lab.ensureBucket(SUFFIX);
  await lab.call('s3api', 'put-bucket-versioning', '--bucket', b, '--versioning-configuration', 'Status=Enabled');
  await lab.gone('s3api', 'delete-bucket-lifecycle', '--bucket', b);
  lab.log(`Bucket ${b} is versioned and has no lifecycle rules.`);
}

export async function reset(lab) {
  await lab.deleteBucket(lab.bucket(SUFFIX));
}

/** The enabled rules that apply to every object (no prefix, tag or size filter). */
async function rules(lab) {
  const b = lab.bucket(SUFFIX);
  if (!(await lab.find('s3api', 'head-bucket', '--bucket', b))) lab.fail(`no bucket ${b}`, `the bucket ${b} (run Setup)`);
  const res = await lab.find('s3api', 'get-bucket-lifecycle-configuration', '--bucket', b);
  const all = res?.Rules ?? [];
  if (!all.length) lab.fail('no lifecycle rules', 'a lifecycle rule for the whole bucket');
  const whole = (r) => {
    const f = r.Filter ?? {};
    const prefix = r.Prefix ?? f.Prefix ?? f.And?.Prefix ?? '';
    return !prefix && !f.Tag && !f.And?.Tags?.length && f.ObjectSizeGreaterThan === undefined && f.ObjectSizeLessThan === undefined && !f.And?.ObjectSizeGreaterThan && !f.And?.ObjectSizeLessThan;
  };
  const enabled = all.filter((r) => r.Status === 'Enabled' && whole(r));
  if (!enabled.length) lab.fail(`${all.length} rule(s), none enabled for the whole bucket`, 'an enabled rule for the whole bucket');
  return enabled;
}

export const checks = [
  async (lab) => {
    const rs = await rules(lab);
    const t = rs.flatMap((r) => r.Transitions ?? []).map((x) => `${x.StorageClass} at ${x.Days}`);
    lab.ok(t.includes('STANDARD_IA at 30') && t.includes('GLACIER at 90'), t.join(', ') || 'no transitions', 'STANDARD_IA at 30, GLACIER at 90');
  },
  async (lab) => {
    const rs = await rules(lab);
    const days = rs.map((r) => r.Expiration?.Days).filter((d) => d !== undefined);
    lab.ok(days.includes(365), days.length ? `expiration at ${days.join(', ')} days` : 'no expiration', 'expiration at 365 days');
  },
  async (lab) => {
    const rs = await rules(lab);
    const days = rs.map((r) => r.NoncurrentVersionExpiration?.NoncurrentDays).filter((d) => d !== undefined);
    lab.ok(days.includes(30), days.length ? `noncurrent versions expire after ${days.join(', ')} days` : 'no noncurrent version expiration', 'NoncurrentDays 30');
  },
  async (lab) => {
    const rs = await rules(lab);
    const days = rs.map((r) => r.AbortIncompleteMultipartUpload?.DaysAfterInitiation).filter((d) => d !== undefined);
    lab.ok(days.includes(7), days.length ? `aborted after ${days.join(', ')} days` : 'incomplete uploads are kept', 'DaysAfterInitiation 7');
  },
];
