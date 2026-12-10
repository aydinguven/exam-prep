// The model solution of every AWS lab task, as API calls, for tests/aws-e2e.mjs. Each one does
// what the task's "## Solution" section tells the user to do.

const queueUrl = async (lab, name) => (await lab.call('sqs', 'get-queue-url', '--queue-name', name)).QueueUrl;
const sqsArn = (lab, name) => `arn:aws:sqs:${lab.region}:${lab.account}:${name}`;

const subnetId = async (lab, name) => (await lab.call('ec2', 'describe-subnets', '--filters', `Name=tag:Name,Values=${name}`)).Subnets[0].SubnetId;
const ec2Trust = { Version: '2012-10-17', Statement: [{ Effect: 'Allow', Principal: { Service: 'ec2.amazonaws.com' }, Action: 'sts:AssumeRole' }] };

export const SOLUTIONS = {
  'res-decouple-01': async (lab) => {
    await lab.call('sqs', 'set-queue-attributes', '--queue-url', await queueUrl(lab, 'examprep-orders-dlq'), '--attributes', {
      MessageRetentionPeriod: '1209600',
      RedriveAllowPolicy: JSON.stringify({ redrivePermission: 'byQueue', sourceQueueArns: [sqsArn(lab, 'examprep-orders')] }),
    });
    await lab.call('sqs', 'set-queue-attributes', '--queue-url', await queueUrl(lab, 'examprep-orders'), '--attributes', {
      VisibilityTimeout: '120',
      RedrivePolicy: JSON.stringify({ deadLetterTargetArn: sqsArn(lab, 'examprep-orders-dlq'), maxReceiveCount: '3' }),
    });
  },

  'sec-iam-01': async (lab) => {
    const role = 'examprep-reports-reader';
    const b = lab.bucket('reports');
    await lab.call('iam', 'update-assume-role-policy', '--role-name', role, '--policy-document', ec2Trust);
    await lab.call('iam', 'put-role-policy', '--role-name', role, '--policy-name', 'read-reports', '--policy-document', {
      Version: '2012-10-17',
      Statement: [
        { Effect: 'Allow', Action: 's3:ListBucket', Resource: `arn:aws:s3:::${b}` },
        { Effect: 'Allow', Action: 's3:GetObject', Resource: `arn:aws:s3:::${b}/*` },
      ],
    });
    if (!(await lab.find('iam', 'get-instance-profile', '--instance-profile-name', role))) {
      await lab.call('iam', 'create-instance-profile', '--instance-profile-name', role);
      await lab.call('iam', 'add-role-to-instance-profile', '--instance-profile-name', role, '--role-name', role);
    }
  },

  'sec-data-01': async (lab) => {
    const b = lab.bucket('customer-files');
    await lab.call('s3api', 'put-public-access-block', '--bucket', b, '--public-access-block-configuration', 'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true');
    await lab.call('s3api', 'put-bucket-versioning', '--bucket', b, '--versioning-configuration', 'Status=Enabled');
    await lab.call('s3api', 'put-bucket-encryption', '--bucket', b, '--server-side-encryption-configuration', { Rules: [{ ApplyServerSideEncryptionByDefault: { SSEAlgorithm: 'aws:kms' }, BucketKeyEnabled: true }] });
    await lab.call('s3api', 'put-bucket-policy', '--bucket', b, '--policy', {
      Version: '2012-10-17',
      Statement: [{ Sid: 'DenyWithoutTLS', Effect: 'Deny', Principal: '*', Action: 's3:*', Resource: [`arn:aws:s3:::${b}`, `arn:aws:s3:::${b}/*`], Condition: { Bool: { 'aws:SecureTransport': 'false' } } }],
    });
  },

  'sec-vpc-01': async (lab) => {
    const vpc = (await lab.findVpc('tiers')).VpcId;
    const make = async (name) => {
      const have = (await lab.call('ec2', 'describe-security-groups', '--filters', `Name=vpc-id,Values=${vpc}`, `Name=group-name,Values=${name}`)).SecurityGroups[0];
      return have?.GroupId ?? (await lab.call('ec2', 'create-security-group', '--vpc-id', vpc, '--group-name', name, '--description', name)).GroupId;
    };
    const web = await make('examprep-web');
    const app = await make('examprep-app');
    const db = await make('examprep-db');
    await lab.call('ec2', 'authorize-security-group-ingress', '--group-id', web, '--protocol', 'tcp', '--port', '443', '--cidr', '0.0.0.0/0');
    await lab.call('ec2', 'authorize-security-group-ingress', '--group-id', app, '--protocol', 'tcp', '--port', '8080', '--source-group', web);
    await lab.call('ec2', 'authorize-security-group-ingress', '--group-id', db, '--protocol', 'tcp', '--port', '5432', '--source-group', app);
  },

  'cost-network-01': async (lab) => {
    const vpc = (await lab.findVpc('private')).VpcId;
    const rt = (await lab.call('ec2', 'describe-route-tables', '--filters', 'Name=tag:Name,Values=examprep-private-rt')).RouteTables[0].RouteTableId;
    await lab.call('ec2', 'create-vpc-endpoint', '--vpc-id', vpc, '--vpc-endpoint-type', 'Gateway', '--service-name', `com.amazonaws.${lab.region}.s3`, '--route-table-ids', rt, '--policy-document', {
      Version: '2012-10-17',
      Statement: [{ Effect: 'Allow', Principal: '*', Action: 's3:*', Resource: [`arn:aws:s3:::examprep-${lab.account}-*`, `arn:aws:s3:::examprep-${lab.account}-*/*`] }],
    });
  },

  'res-decouple-02': async (lab) => {
    const topic = `arn:aws:sns:${lab.region}:${lab.account}:examprep-order-events`;
    for (const q of ['billing', 'shipping']) {
      const arn = sqsArn(lab, `examprep-${q}`);
      const policy = { Version: '2012-10-17', Statement: [{ Effect: 'Allow', Principal: { Service: 'sns.amazonaws.com' }, Action: 'sqs:SendMessage', Resource: arn, Condition: { ArnEquals: { 'aws:SourceArn': topic } } }] };
      await lab.call('sqs', 'set-queue-attributes', '--queue-url', await queueUrl(lab, `examprep-${q}`), '--attributes', { Policy: JSON.stringify(policy) });
      await lab.call('sns', 'subscribe', '--topic-arn', topic, '--protocol', 'sqs', '--notification-endpoint', arn, '--attributes', 'RawMessageDelivery=true');
    }
  },

  'res-scaling-01': async (lab) => {
    const subnets = [await subnetId(lab, 'examprep-web-a'), await subnetId(lab, 'examprep-web-b')];
    await lab.call('autoscaling', 'create-auto-scaling-group', '--auto-scaling-group-name', 'examprep-web-asg', '--launch-template', 'LaunchTemplateName=examprep-web,Version=$Latest', '--min-size', '0', '--max-size', '4', '--desired-capacity', '0', '--vpc-zone-identifier', subnets.join(','));
    await lab.call('autoscaling', 'put-scaling-policy', '--auto-scaling-group-name', 'examprep-web-asg', '--policy-name', 'cpu50', '--policy-type', 'TargetTrackingScaling', '--target-tracking-configuration', { PredefinedMetricSpecification: { PredefinedMetricType: 'ASGAverageCPUUtilization' }, TargetValue: 50 });
  },

  'cost-storage-01': async (lab) => {
    await lab.call('s3api', 'put-bucket-lifecycle-configuration', '--bucket', lab.bucket('app-logs'), '--lifecycle-configuration', {
      Rules: [
        {
          ID: 'logs',
          Status: 'Enabled',
          Filter: {},
          Transitions: [
            { Days: 30, StorageClass: 'STANDARD_IA' },
            { Days: 90, StorageClass: 'GLACIER' },
          ],
          Expiration: { Days: 365 },
          NoncurrentVersionExpiration: { NoncurrentDays: 30 },
          AbortIncompleteMultipartUpload: { DaysAfterInitiation: 7 },
        },
      ],
    });
  },

  'perf-database-01': async (lab) => {
    const t = 'examprep-sessions';
    await lab.call('dynamodb', 'update-table', '--table-name', t, '--billing-mode', 'PAY_PER_REQUEST');
    await lab.call('dynamodb', 'wait', 'table-exists', '--table-name', t);
    await lab.call('dynamodb', 'update-continuous-backups', '--table-name', t, '--point-in-time-recovery-specification', 'PointInTimeRecoveryEnabled=true');
    await lab.call('dynamodb', 'update-time-to-live', '--table-name', t, '--time-to-live-specification', 'Enabled=true,AttributeName=expiresAt');
    await lab.call('dynamodb', 'update-table', '--table-name', t, '--deletion-protection-enabled');
  },

  'res-serverless-01': async (lab) => {
    const fn = 'examprep-jobs-worker';
    await lab.call('iam', 'attach-role-policy', '--role-name', fn, '--policy-arn', 'arn:aws:iam::aws:policy/service-role/AWSLambdaSQSQueueExecutionRole');
    await lab.call('sqs', 'set-queue-attributes', '--queue-url', await queueUrl(lab, 'examprep-jobs'), '--attributes', 'VisibilityTimeout=180');
    await lab.call('lambda', 'put-function-concurrency', '--function-name', fn, '--reserved-concurrent-executions', '5');
    await lab.call('lambda', 'create-event-source-mapping', '--function-name', fn, '--event-source-arn', sqsArn(lab, 'examprep-jobs'), '--batch-size', '10');
  },

  'gov-security-01': async (lab) => {
    const b = lab.bucket('bedrock-logs');
    await lab.call('s3api', 'put-bucket-policy', '--bucket', b, '--policy', {
      Version: '2012-10-17',
      Statement: [
        {
          Sid: 'AmazonBedrockLogsWrite',
          Effect: 'Allow',
          Principal: { Service: 'bedrock.amazonaws.com' },
          Action: 's3:PutObject',
          Resource: `arn:aws:s3:::${b}/invocations/AWSLogs/${lab.account}/BedrockModelInvocationLogs/*`,
          Condition: { StringEquals: { 'aws:SourceAccount': lab.account }, ArnLike: { 'aws:SourceArn': `arn:aws:bedrock:${lab.region}:${lab.account}:*` } },
        },
      ],
    });
    await lab.call('bedrock', 'put-model-invocation-logging-configuration', '--logging-config', {
      s3Config: { bucketName: b, keyPrefix: 'invocations' },
      textDataDeliveryEnabled: true,
      imageDataDeliveryEnabled: false,
      embeddingDataDeliveryEnabled: false,
      videoDataDeliveryEnabled: false,
    });
  },

  'gov-compliance-01': async (lab) => {
    await lab.call('cloudtrail', 'create-trail', '--name', 'examprep-trail', '--s3-bucket-name', lab.bucket('trail'), '--is-multi-region-trail', '--enable-log-file-validation');
    await lab.call('cloudtrail', 'start-logging', '--name', 'examprep-trail');
  },

  'gov-security-02': async (lab) => {
    await lab.call('iam', 'put-role-policy', '--role-name', 'examprep-chat-app', '--policy-name', 'invoke-nova-micro', '--policy-document', {
      Version: '2012-10-17',
      Statement: [{ Effect: 'Allow', Action: ['bedrock:InvokeModel', 'bedrock:InvokeModelWithResponseStream'], Resource: `arn:aws:bedrock:${lab.region}::foundation-model/amazon.nova-micro-v1:0` }],
    });
  },

  'rai-practices-01': async (lab) => {
    const g = await lab.call('bedrock', 'create-guardrail', '--name', 'examprep-support', '--blocked-input-messaging', "Sorry, I can't help with that.", '--blocked-outputs-messaging', "Sorry, I can't help with that.",
      '--content-policy-config', { filtersConfig: ['HATE', 'INSULTS', 'SEXUAL', 'VIOLENCE'].map((type) => ({ type, inputStrength: 'HIGH', outputStrength: 'HIGH' })) },
      '--topic-policy-config', { topicsConfig: [{ name: 'Investment advice', type: 'DENY', definition: 'Recommendations or opinions about buying, selling or holding stocks, funds, bonds or other investments.', examples: ['Should I buy shares of this company?'] }] },
      '--sensitive-information-policy-config', { piiEntitiesConfig: [{ type: 'EMAIL', action: 'ANONYMIZE' }, { type: 'PHONE', action: 'ANONYMIZE' }] });
    await lab.call('bedrock', 'create-guardrail-version', '--guardrail-identifier', g.guardrailId);
  },
};

/** Tasks the emulator cannot run, with the reason. They are checked against real AWS by hand. */
export const SKIP = {
  'rai-practices-01': 'moto has no Amazon Bedrock guardrails',
};

/** Single checks the emulator cannot answer (by position), with the reason: they may fail there. */
export const EMULATOR_GAPS = {
  'res-decouple-01': { 3: 'moto does not keep the RedriveAllowPolicy attribute' },
};
