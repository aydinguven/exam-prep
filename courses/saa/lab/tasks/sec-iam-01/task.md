---
id: sec-iam-01
title: An instance role that reads one bucket
domain: secure
competency: sec-iam
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Free: IAM roles and instance profiles cost nothing, and the bucket stays empty."
docs:
  - label: IAM roles for Amazon EC2
    url: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html
  - label: Policy examples for Amazon S3
    url: https://docs.aws.amazon.com/AmazonS3/latest/userguide/example-policies-s3.html
---

## Task

A reporting server on EC2 must read the files in the bucket `examprep-{{account}}-{{region}}-reports`, and nothing else. Setup created that bucket and the role `examprep-reports-reader`. A colleague started the role but gave it the wrong trust policy and no permissions. Fix it so that:

1. Only **EC2** can assume `examprep-reports-reader`; no other service can.
2. The role can **list** the bucket and **read** (get) its objects.
3. The role **cannot** upload or delete objects in the bucket, and cannot read any other bucket. Grant only what is needed rather than `s3:*`.
4. An **instance profile** named `examprep-reports-reader` holds the role, so the role can be given to an instance.

You do not need to launch an instance.

## Hints

### Hint

The trust policy is the role's *Trust relationships* tab in the IAM console. Its principal is a service: `ec2.amazonaws.com`.

### Hint

`s3:ListBucket` applies to the bucket ARN (`arn:aws:s3:::NAME`); `s3:GetObject` applies to object ARNs (`arn:aws:s3:::NAME/*`). One statement with both resources works, two statements are clearer.

### Hint

When you create a role for EC2 in the console, the console makes the instance profile for you. With the CLI it is two commands: `aws iam create-instance-profile` and `aws iam add-role-to-instance-profile`.

## Checks

- Only EC2 can assume examprep-reports-reader
- The role can list the reports bucket and read its objects
- The role cannot write or delete there, or read other buckets
- Instance profile examprep-reports-reader holds the role

## Solution

`trust.json`:

```json
{
  "Version": "2012-10-17",
  "Statement": [{ "Effect": "Allow", "Principal": { "Service": "ec2.amazonaws.com" }, "Action": "sts:AssumeRole" }]
}
```

`read-reports.json`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    { "Effect": "Allow", "Action": "s3:ListBucket", "Resource": "arn:aws:s3:::examprep-{{account}}-{{region}}-reports" },
    { "Effect": "Allow", "Action": "s3:GetObject", "Resource": "arn:aws:s3:::examprep-{{account}}-{{region}}-reports/*" }
  ]
}
```

```bash
aws iam update-assume-role-policy --role-name examprep-reports-reader --policy-document file://trust.json
aws iam put-role-policy --role-name examprep-reports-reader --policy-name read-reports --policy-document file://read-reports.json
aws iam create-instance-profile --instance-profile-name examprep-reports-reader
aws iam add-role-to-instance-profile --instance-profile-name examprep-reports-reader --role-name examprep-reports-reader
```

Why it works: a role has two policies that answer different questions. The trust policy says **who may assume the role** (here the EC2 service, on behalf of an instance). The permissions policy says **what the role may do** once assumed. An instance cannot hold a role directly. It holds an instance profile, which is a container for one role. The instance metadata service then hands the role's temporary credentials to the software on the instance. That is why the exam's answer for "an application on EC2 needs AWS access" is always an instance role, never access keys stored on the instance. The two S3 actions need two resource forms because listing is an operation on the bucket and reading is an operation on objects.
