// The AWS lab runner without AWS: a fake `aws` answers, so these tests pin down the account guard,
// the result format the app parses, the policy evaluator the checks rely on, and the cleanup's
// rules. tests/aws-e2e.mjs runs the real tasks against an emulator.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { loadAwsCourses } from '../scripts/courses.mjs';
import { checkTitlesOf, createLab, listAwsTaskIds, loadAwsTask, makeAwsExec, runAwsTaskAction, validateAwsSettings, validateRegions } from '../scripts/aws-lab.mjs';
import { policyDecision, wildcard, zipBuffer } from '../scripts/aws-lab-helpers.mjs';
import { SWEEPERS, scanAws, scanLine, SCAN_TAG, validEmail } from '../scripts/aws-lab-cleanup.mjs';
import { cliVersion, explainSignInError, runAwsLogin } from '../scripts/aws-login.mjs';

const ACCOUNT = '123456789012';
const settings = { profile: 'study', region: 'eu-west-1', account: ACCOUNT };

// A course of its own with one task, so the runner tests do not depend on any real course.
const fixtureDir = mkdtempSync(join(tmpdir(), 'awslab-test-'));
const demo = { id: 'demo', code: 'DEMO', tasksDir: fixtureDir };
mkdirSync(join(fixtureDir, 'q-01'));
writeFileSync(
  join(fixtureDir, 'q-01', 'task.md'),
  '---\nid: q-01\nhost: aws\ncost: "Free, nothing is created."\n---\n\n## Task\n\nx\n\n## Checks\n\n- Queue examprep-a keeps messages for 14 days\n- Queue examprep-a has a visibility timeout of 120 seconds\n- Queue examprep-a moves a message after 3 receives\n\n## Solution\n\nx\n',
);
writeFileSync(
  join(fixtureDir, 'q-01', 'task.mjs'),
  `const attrs = async (lab) => {
  const url = (await lab.call('sqs', 'get-queue-url', '--queue-name', 'examprep-a')).QueueUrl;
  return (await lab.call('sqs', 'get-queue-attributes', '--queue-url', url, '--attribute-names', 'All')).Attributes;
};
export const setup = async (lab) => lab.call('sqs', 'create-queue', '--queue-name', 'examprep-a');
export const reset = async () => {};
export const checks = [
  async (lab) => lab.expect(Number((await attrs(lab)).MessageRetentionPeriod), 1209600, 'MessageRetentionPeriod'),
  async (lab) => lab.expect(Number((await attrs(lab)).VisibilityTimeout), 120, 'VisibilityTimeout'),
  async (lab) => lab.expect(JSON.parse((await attrs(lab)).RedrivePolicy).maxReceiveCount, 3, 'maxReceiveCount'),
];
`,
);

/** A fake `aws`: answers from a table of handlers by "service op", records every call. */
function fakeAws(handlers = {}, { account = ACCOUNT } = {}) {
  const calls = [];
  const exec = async (args) => {
    calls.push(args);
    const key = `${args[0]} ${args[1]}`;
    if (key === 'sts get-caller-identity') return { code: 0, stdout: JSON.stringify({ Account: account, Arn: `arn:aws:iam::${account}:user/me`, UserId: 'X' }), stderr: '' };
    const h = handlers[key];
    if (!h) return { code: 254, stdout: '', stderr: `An error occurred (ResourceNotFoundException) when calling ${key}: not found` };
    const res = await h(args);
    return typeof res === 'string' ? { code: 0, stdout: res, stderr: '' } : { code: 0, stdout: JSON.stringify(res ?? {}), stderr: '' };
  };
  return { exec, calls };
}

describe('AWS lab settings', () => {
  it('accepts a profile, Region and account, and rejects what could not be one', () => {
    assert.equal(validateAwsSettings(settings).ok, true);
    assert.equal(validateAwsSettings({ ...settings, profile: '' }).ok, true, 'the default profile');
    assert.equal(validateAwsSettings({ ...settings, profile: 'a b' }).ok, false);
    assert.equal(validateAwsSettings({ ...settings, profile: '--endpoint-url' }).ok, true, 'still one argv item, passed after --profile');
    assert.equal(validateAwsSettings({ ...settings, region: 'eu-west-1; rm -rf /' }).ok, false);
    assert.equal(validateAwsSettings({ ...settings, account: '1234' }).ok, false);
    assert.equal(validateAwsSettings({ ...settings, account: '' }, { requireAccount: false }).ok, true);
  });

  it('keeps only valid, distinct Regions, the lab Region first', () => {
    assert.deepEqual(validateRegions(['us-east-1', 'bad region', 'eu-west-1'], 'eu-west-1'), ['eu-west-1', 'us-east-1']);
  });
});

describe('AWS lab runner', () => {
  it('stops before any change when the profile reaches another account', async () => {
    const { exec, calls } = fakeAws({}, { account: '999999999999' });
    const res = await runAwsTaskAction(demo, { action: 'setup', id: 'q-01' }, settings, () => {}, { exec });
    assert.equal(res.ok, false);
    assert.match(res.stderr, /reaches account 999999999999.*set up for account 123456789012.*Nothing was changed/s);
    assert.deepEqual(calls.map((c) => `${c[0]} ${c[1]}`), ['sts get-caller-identity']);
  });

  it('runs the CLI with the profile and Region as separate arguments, JSON for objects', async () => {
    const { exec, calls } = fakeAws({ 'sqs get-queue-url': () => ({}), 'sqs create-queue': () => ({ QueueUrl: 'u' }) });
    const lab = createLab({ course: demo, settings, exec });
    await lab.call('sqs', 'create-queue', '--queue-name', 'examprep-x', '--tags', { a: 'b c' });
    const last = calls.at(-1);
    assert.deepEqual(last.slice(0, 6), ['sqs', 'create-queue', '--queue-name', 'examprep-x', '--tags', '{"a":"b c"}']);
    assert.deepEqual(last.slice(-6), ['--output', 'json', '--region', 'eu-west-1', '--profile', 'study']);
  });

  it('prints PASS and FAIL lines, detail lines and the result line the app reads', async () => {
    const { exec } = fakeAws({
      'sqs get-queue-url': () => ({ QueueUrl: 'https://q/examprep-a' }),
      'sqs get-queue-attributes': () => ({ Attributes: { MessageRetentionPeriod: '1209600', VisibilityTimeout: '30', RedrivePolicy: JSON.stringify({ maxReceiveCount: 5 }) } }),
    });
    const res = await runAwsTaskAction(demo, { action: 'check', id: 'q-01', verbose: true }, settings, () => {}, { exec });
    assert.equal(res.ok, true, res.stderr);
    assert.match(res.stdout, /^DEMO1 q-01 100$/m);
    assert.match(res.stdout, /PASS {2}Queue examprep-a keeps messages for 14 days/);
    assert.match(res.stdout, /FAIL {2}Queue examprep-a moves a message after 3 receives/);
    const details = res.stdout.split('\n').filter((l) => l.startsWith('DEMO1D '));
    assert.equal(details.length, 2);
    const [, task, idx, , , cmdB64, outB64, trace] = details[1].split(' ');
    assert.equal(task, 'q-01');
    assert.equal(idx, '2');
    assert.match(Buffer.from(cmdB64, 'base64').toString(), /aws sqs get-queue-attributes/);
    assert.match(Buffer.from(outB64, 'base64').toString(), /Found: maxReceiveCount 5\nExpected: maxReceiveCount 3/);
    assert.equal(trace, '-');
  });

  it('refuses actions other than setup, check and reset', async () => {
    const { exec } = fakeAws();
    const res = await runAwsTaskAction(demo, { action: 'shell', id: 'q-01' }, settings, () => {}, { exec });
    assert.equal(res.ok, false);
  });
});

describe('AWS lab tasks', () => {
  for (const course of loadAwsCourses()) {
    for (const id of listAwsTaskIds(course)) {
      it(`${course.id} ${id}: one check per line of task.md, examprep- names only`, async () => {
        const task = await loadAwsTask(course, id);
        const md = readFileSync(join(task.dir, 'task.md'), 'utf8');
        assert.equal(task.module.checks.length, checkTitlesOf(md).length);
        assert.equal(typeof task.module.setup, 'function');
        assert.equal(typeof task.module.reset, 'function');
        assert.match(md, /^cost: .{10,}/m, 'a cost line');
        // Every quoted resource name in the module is one the cleanup can find.
        const src = readFileSync(join(task.dir, 'task.mjs'), 'utf8');
        for (const [, name] of src.matchAll(/const [A-Z_]+ = '([a-z0-9-]+)';/g)) {
          if (/^(examprep-|[a-z]+-?[a-z]*$)/.test(name)) continue;
          assert.fail(`${name} does not start with examprep-`);
        }
      });
    }
  }
});

describe('IAM policy evaluation', () => {
  const doc = {
    Version: '2012-10-17',
    Statement: [
      { Effect: 'Allow', Action: ['s3:Get*', 's3:ListBucket'], Resource: ['arn:aws:s3:::b', 'arn:aws:s3:::b/*'] },
      { Effect: 'Deny', Action: 's3:*', Resource: '*', Condition: { Bool: { 'aws:SecureTransport': 'false' } } },
    ],
  };

  it('allows what an Allow matches, with wildcards, actions without regard to case', () => {
    assert.equal(policyDecision([doc], 's3:GetObject', 'arn:aws:s3:::b/k'), 'allow');
    assert.equal(policyDecision([doc], 'S3:getobject', 'arn:aws:s3:::b/k'), 'allow');
    assert.equal(policyDecision([doc], 's3:PutObject', 'arn:aws:s3:::b/k'), 'implicit');
    assert.equal(policyDecision([doc], 's3:GetObject', 'arn:aws:s3:::other/k'), 'implicit');
  });

  it('lets an explicit Deny win, and only when its condition holds', () => {
    assert.equal(policyDecision([doc], 's3:GetObject', 'arn:aws:s3:::b/k', { context: { 'aws:SecureTransport': 'false' } }), 'deny');
    assert.equal(policyDecision([doc], 's3:GetObject', 'arn:aws:s3:::b/k', { context: { 'aws:SecureTransport': 'true' } }), 'allow');
  });

  it('never counts an Allow whose condition key or operator it does not know', () => {
    const odd = { Statement: [{ Effect: 'Allow', Action: '*', Resource: '*', Condition: { NumericLessThan: { 'aws:MultiFactorAuthAge': '3600' } } }] };
    assert.equal(policyDecision([odd], 's3:GetObject', 'x', { context: { 'aws:MultiFactorAuthAge': '10' } }), 'implicit');
    const keyed = { Statement: [{ Effect: 'Allow', Action: '*', Resource: '*', Condition: { StringEquals: { 'aws:SourceAccount': '1' } } }] };
    assert.equal(policyDecision([keyed], 's3:GetObject', 'x'), 'implicit');
  });

  it('matches principals of resource policies', () => {
    const p = JSON.stringify({ Statement: [{ Effect: 'Allow', Principal: { Service: 'sns.amazonaws.com' }, Action: 'sqs:SendMessage', Resource: 'q', Condition: { ArnEquals: { 'aws:SourceArn': 'arn:aws:sns:r:1:t' } } }] });
    assert.equal(policyDecision([p], 'sqs:SendMessage', 'q', { principal: 'sns.amazonaws.com', context: { 'aws:SourceArn': 'arn:aws:sns:r:1:t' } }), 'allow');
    assert.equal(policyDecision([p], 'sqs:SendMessage', 'q', { principal: 'arn:aws:iam::1:root', context: { 'aws:SourceArn': 'arn:aws:sns:r:1:t' } }), 'implicit');
    assert.equal(policyDecision([p], 'sqs:SendMessage', 'q', { principal: 'sns.amazonaws.com', context: { 'aws:SourceArn': 'arn:aws:sns:r:1:other' } }), 'implicit');
  });

  it('reads URL-encoded policy documents, as IAM returns them', () => {
    assert.equal(policyDecision([encodeURIComponent(JSON.stringify(doc))], 's3:ListBucket', 'arn:aws:s3:::b'), 'allow');
    assert.equal(wildcard('arn:aws:s3:::examprep-1-*', 'arn:aws:s3:::examprep-1-eu-west-1-x'), true);
    assert.equal(wildcard('a.b', 'axb'), false, 'dots are literal');
  });
});

describe('Lambda code zip', () => {
  it('writes a zip with the local headers, central directory and end record', () => {
    const buf = zipBuffer({ 'index.py': 'print(1)\n' });
    assert.equal(buf.readUInt32LE(0), 0x04034b50);
    assert.equal(buf.readUInt32LE(buf.length - 22), 0x06054b50);
    assert.equal(buf.readUInt16LE(buf.length - 22 + 10), 1, 'one entry');
    assert.ok(buf.includes(Buffer.from('print(1)\n')));
  });
});

describe('AWS lab cleanup', () => {
  it('deletes in an order AWS accepts: users of a thing before the thing', () => {
    const order = SWEEPERS.map((s) => s.id);
    const before = (a, b) => assert.ok(order.indexOf(a) < order.indexOf(b), `${a} before ${b}`);
    before('asg', 'launch-templates');
    before('lambda', 'queues');
    before('lambda', 'iam');
    before('vpc-endpoints', 'vpcs');
    before('security-groups', 'vpcs');
    before('stacks', 'vpcs');
    before('trails', 'buckets');
    before('bedrock-logging', 'buckets');
    assert.equal(SWEEPERS.find((s) => s.id === 'budget').optional, 'budget');
  });

  it('a scan of an account without lab resources finds nothing, and changes nothing', async () => {
    const empty = {
      'autoscaling describe-auto-scaling-groups': () => ({ AutoScalingGroups: [] }),
      'ec2 describe-launch-templates': () => ({ LaunchTemplates: [] }),
      'lambda list-functions': () => ({ Functions: [{ FunctionName: 'my-own-function' }] }),
      'cloudwatch describe-alarms': () => ({ MetricAlarms: [] }),
      'bedrock get-model-invocation-logging-configuration': () => ({ loggingConfig: { s3Config: { bucketName: 'company-logs' } } }),
      'logs describe-log-groups': () => ({ logGroups: [] }),
      'bedrock list-guardrails': () => ({ guardrails: [] }),
      'bedrock-agent list-prompts': () => ({ promptSummaries: [] }),
      'cloudtrail describe-trails': () => ({ trailList: [{ Name: 'org-trail' }] }),
      'sns list-topics': () => ({ Topics: [] }),
      'sqs list-queues': () => ({}),
      'dynamodb list-tables': () => ({ TableNames: ['orders'] }),
      'ec2 describe-vpcs': () => ({ Vpcs: [] }),
      'ec2 describe-vpc-endpoints': () => ({ VpcEndpoints: [] }),
      'ec2 describe-security-groups': () => ({ SecurityGroups: [] }),
      'cloudformation describe-stacks': () => ({ Stacks: [] }),
      's3api list-buckets': () => ({ Buckets: [{ Name: 'examprep-999999999999-eu-west-1-x' }, { Name: 'mine' }] }),
      'iam list-instance-profiles': () => ({ InstanceProfiles: [] }),
      'iam list-roles': () => ({ Roles: [{ RoleName: 'Admin' }] }),
      'iam list-policies': () => ({ Policies: [] }),
      'resourcegroupstaggingapi get-resources': () => ({ ResourceTagMappingList: [] }),
    };
    const { exec, calls } = fakeAws(empty);
    const scan = await scanAws(demo, settings, ['eu-west-1'], () => {}, { exec, includeBudget: false });
    assert.deepEqual(scan.found, [], JSON.stringify(scan.found));
    const changing = calls.filter((c) => /^(delete|remove|put|create|update|detach|revoke|stop|start|terminate)/.test(c[1]));
    assert.deepEqual(changing, []);
    assert.ok(scanLine(scan).startsWith(`${SCAN_TAG} `));
  });

  it('checks e-mail addresses for the budget alert', () => {
    assert.equal(validEmail('me@example.com'), true);
    assert.equal(validEmail('me@example'), false);
    assert.equal(validEmail('a b@example.com'), false);
  });
});

describe('AWS sign-in from the app', () => {
  /** A fake `aws` for the sign-in: answers by the first words of the command, records every call. */
  function fakeCli({ version = '2.33.8', sso = false, keys = '', session = false, loginCode = 0, loginText = 'Updated profile study.\n', identity = true } = {}) {
    const calls = [];
    const answers = [];
    const exec = async (args, { onChunk, answer } = {}) => {
      calls.push(args.join(' '));
      if (args[0] === 'login' && answer) answers.push(answer.text);
      const key = args.slice(0, 2).join(' ');
      if (args[0] === '--version') return { code: 0, stdout: `aws-cli/${version} Python/3.13.11 Windows/11 exe/AMD64\n`, stderr: '' };
      if (key === 'configure get') {
        if (sso && args[2] === 'sso_session') return { code: 0, stdout: 'my-sso\n', stderr: '' };
        if (session && args[2] === 'login_session') return { code: 0, stdout: 'arn:aws:iam::1:user/old\n', stderr: '' };
        return { code: 1, stdout: '', stderr: '' };
      }
      if (key === 'configure list')
        return { code: 0, stdout: keys ? `access_key : ****************ABCD : ${keys} :\n` : 'access_key : <not set> : None : None\n', stderr: '' };
      if (args[0] === 'login' || key === 'sso login') {
        onChunk?.('stdout', loginText);
        return { code: loginCode, stdout: loginText, stderr: loginCode ? 'EOF when reading a line' : '' };
      }
      if (key === 'sts get-caller-identity')
        return identity
          ? { code: 0, stdout: JSON.stringify({ Account: ACCOUNT, Arn: `arn:aws:iam::${ACCOUNT}:user/me` }), stderr: '' }
          : { code: 255, stdout: '', stderr: 'Unable to locate credentials.' };
      return { code: 2, stdout: '', stderr: `unexpected: ${args.join(' ')}` };
    };
    return { exec, calls, answers };
  }
  const login = (opts, input = { profile: 'study', region: 'eu-west-1' }) => {
    const cli = fakeCli(opts);
    let shown = '';
    return runAwsLogin(input, (_s, t) => (shown += t), { exec: cli.exec }).then((res) => ({ res, calls: cli.calls, answers: cli.answers, shown }));
  };

  it('reads the version of the CLI', () => {
    assert.deepEqual(cliVersion('aws-cli/2.33.8 Python/3.13.11 Windows/11 exe/AMD64'), [2, 33, 8]);
    assert.equal(cliVersion('command not found'), null);
  });

  it('signs a plain profile in with aws login, into that profile and Region, and shows what the CLI prints', async () => {
    const { res, calls, shown } = await login();
    assert.equal(res.ok, true);
    assert.ok(calls.includes('login --profile study --region eu-west-1'));
    assert.ok(!calls.some((c) => c.startsWith('sso login')));
    assert.match(shown, /Updated profile study/);
    assert.match(shown, new RegExp(`account ${ACCOUNT}`));
  });

  it('signs an IAM Identity Center profile in with aws sso login and never runs aws login over it', async () => {
    const { res, calls } = await login({ sso: true, version: '2.20.0' });
    assert.equal(res.ok, true);
    assert.ok(calls.includes('sso login --profile study'));
    assert.ok(!calls.some((c) => c.startsWith('login ')));
  });

  it('refuses without a profile name, so that [default] is never rewritten', async () => {
    const { res, calls } = await login({}, { profile: '', region: 'eu-west-1' });
    assert.equal(res.ok, false);
    assert.deepEqual(calls, []);
  });

  it('leaves a profile with credentials of another kind alone', async () => {
    for (const keys of ['shared-credentials-file', 'assume-role', 'custom-process']) {
      const { res, calls } = await login({ keys });
      assert.equal(res.ok, false, keys);
      assert.match(res.stderr, /credentials of its own/);
      assert.ok(!calls.some((c) => c.startsWith('login ')), keys);
    }
  });

  it('signs in again a profile that aws login made before, whatever its cached keys look like', async () => {
    const { res, calls } = await login({ session: true, keys: 'login' });
    assert.equal(res.ok, true);
    assert.ok(calls.includes('login --profile study --region eu-west-1'));
  });

  it('names the proxy when the CLI cannot reach AWS after the browser step', () => {
    for (const said of [
      'Could not connect to the endpoint URL: "https://eu-central-1.signin.aws.amazon.com/v1/token"',
      'Connect timeout on endpoint URL: "https://us-east-1.signin.aws.amazon.com/v1/token"',
      'SSL validation failed for https://sts.eu-central-1.amazonaws.com/ [SSL: CERTIFICATE_VERIFY_FAILED]',
    ]) {
      const text = explainSignInError(`aws: [ERROR]: ${said}`);
      assert.ok(text.startsWith(`aws: [ERROR]: ${said}`));
      assert.match(text, /HTTPS_PROXY/);
    }
    assert.doesNotMatch(explainSignInError('aws: [ERROR]: Failed to retrieve an authorization code.'), /HTTPS_PROXY/);
  });

  it('says so when the CLI is too old for aws login', async () => {
    const { res, calls } = await login({ version: '2.31.9' });
    assert.equal(res.ok, false);
    assert.match(res.stderr, /2\.32\.0 or newer/);
    assert.ok(!calls.some((c) => c.startsWith('login ')));
  });

  it('counts the sign-in only when AWS then says who the profile is', async () => {
    const { res } = await login({ identity: false });
    assert.equal(res.ok, false);
    assert.match(res.stderr, /Sign in to AWS/);
  });

  it('does not call it signed in when the CLI asked to overwrite another sign-in, even if the old one still works', async () => {
    const question = 'Profile study is already configured to use session arn:a. Do you want to overwrite it to use arn:b instead? (y/n): ';
    for (const identity of [false, true]) {
      const { res, answers, shown } = await login({ session: true, loginCode: 255, loginText: question, identity });
      assert.equal(res.ok, false, `identity ${identity}`);
      assert.match(res.stderr, /Press "Replace the sign-in"/);
      assert.doesNotMatch(shown, /Signed in:/);
      assert.deepEqual(answers, [], 'the question is never answered unasked');
    }
  });

  it('answers the overwrite question with yes only when the user chose to replace the sign-in', async () => {
    const { res, answers } = await login({ session: true }, { profile: 'study', region: 'eu-west-1', replace: true });
    assert.equal(res.ok, true);
    assert.deepEqual(answers, ['y\n']);
  });
});

describe('running the AWS CLI', () => {
  // A stand-in for aws that reports what it was given as its input. Windows starts only a real
  // aws.exe, so this runs on the other systems; the rule it guards matters most on Windows, where
  // the null device counts as a terminal and the CLI then asks questions nobody can answer.
  it('gives the CLI a closed pipe as input, never a device it could take for a terminal', { skip: process.platform === 'win32' }, async () => {
    const bin = mkdtempSync(join(tmpdir(), 'awslab-bin-'));
    const fake = join(bin, 'aws');
    writeFileSync(
      fake,
      [
        '#!/usr/bin/env node',
        "const fs = require('node:fs');",
        'const stat = fs.fstatSync(0);',
        "let input = '';",
        "process.stdin.on('data', (d) => (input += d));",
        "process.stdin.on('end', () => console.log(JSON.stringify({ device: stat.isCharacterDevice(), tty: process.stdin.isTTY === true, input })));",
      ].join('\n'),
    );
    chmodSync(fake, 0o755);
    const exec = makeAwsExec({ env: { ...process.env, PATH: `${bin}${delimiter}${process.env.PATH}` } });

    const plain = await exec(['sts', 'get-caller-identity'], { timeoutMs: 10_000 });
    assert.equal(plain.code, 0, plain.stderr);
    assert.deepEqual(JSON.parse(plain.stdout), { device: false, tty: false, input: '' });
  });
});
