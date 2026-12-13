---
id: gov-compliance-01
title: An audit trail of API calls
domain: gov
competency: gov-compliance
host: aws
minutes: 10
difficulty: 1
kind: build
cost: "Free if this is the only trail in the account: the first copy of management events is free, and S3 stores a few small log files. If the account already has a trail (an organization trail counts), this one is an extra copy, billed at $2.00 per 100,000 management events. Reset the task the same day."
docs:
  - label: Creating a trail with the AWS CLI
    url: https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-create-and-update-a-trail-by-using-the-aws-cli.html
  - label: Validating CloudTrail log file integrity
    url: https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-log-file-validation-intro.html
---

## Task

An auditor asks who called which AWS API, including the Amazon Bedrock and SageMaker AI APIs, and wants proof that the records were not changed afterwards. Setup created the bucket `examprep-{{account}}-{{region}}-trail`, with the bucket policy CloudTrail needs for a trail named `examprep-trail`. Create the trail so that:

1. The trail **`examprep-trail`** delivers its log files to that bucket.
2. It records events from **all Regions**.
3. **Log file validation** is on, so changes to the log files can be detected.
4. The trail is **logging**.

## Hints

### Hint

CloudTrail console, *Trails*, *Create trail*: choose *Use existing S3 bucket*. Clear *SSE-KMS encryption* for this task (it would need a KMS key policy); keep *Log file validation*. A trail made in the console records all Regions.

### Hint

With the CLI, `create-trail` makes the trail and `start-logging` starts it; a trail made by `create-trail` does not log until then.

## Checks

- Trail examprep-trail delivers to the trail bucket
- The trail records all Regions
- Log file validation is on
- The trail is logging

## Solution

```bash
aws cloudtrail create-trail --name examprep-trail --s3-bucket-name examprep-{{account}}-{{region}}-trail --is-multi-region-trail --enable-log-file-validation
aws cloudtrail start-logging --name examprep-trail
```

Why it works: CloudTrail records management events (API calls that create, change or delete resources, and many that read them) with who made them, when, from where and with what parameters. That answers "who did what"; model invocation logs answer "what was asked and answered". The 90-day event history is there without a trail; a trail keeps the records in S3 as long as you want, which audits need. Log file validation adds a signed digest file every hour, with a hash of each log file; `aws cloudtrail validate-logs` then shows whether a file was changed or deleted. For records nobody can delete, add S3 Object Lock or deliver to a bucket in a separate log-archive account.
