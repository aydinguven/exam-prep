---
id: sec-data-01
title: Lock down a bucket of customer files
domain: secure
competency: sec-data
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Practically free: the bucket stays empty, and S3 and AWS KMS (with the AWS managed key) charge only for a few requests."
docs:
  - label: Blocking public access to your Amazon S3 storage
    url: https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html
  - label: Using server-side encryption with AWS KMS keys (SSE-KMS)
    url: https://docs.aws.amazon.com/AmazonS3/latest/userguide/UsingKMSEncryption.html
  - label: Retaining multiple versions of objects with S3 Versioning
    url: https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html
---

## Task

The bucket `examprep-{{account}}-{{region}}-customer-files` will hold scanned contracts. Setup created it with weaker settings than the security team asks for. Change the bucket so that:

1. All four **Block Public Access** settings of the bucket are on.
2. **Versioning** is enabled, so an overwritten or deleted contract can be recovered.
3. New objects are encrypted by default with **SSE-KMS** using the AWS managed key for S3 (`aws/s3`), with an **S3 Bucket Key** to cut KMS requests.
4. The bucket policy **denies every request that does not use TLS** (HTTPS), for the bucket and its objects.

## Hints

### Hint

All four settings are on the bucket's *Permissions* tab and *Properties* tab in the S3 console. For the default encryption, choose *SSE-KMS*, then *Choose from your AWS KMS keys* and `aws/s3`, and enable *Bucket Key*.

### Hint

The TLS rule is a `Deny` statement for `s3:*` with the condition `"Bool": { "aws:SecureTransport": "false" }`, for any principal.

### Hint

A policy statement for a bucket and its objects lists two resources: `arn:aws:s3:::NAME` and `arn:aws:s3:::NAME/*`.

## Checks

- All four Block Public Access settings are on
- Versioning is enabled
- Default encryption is SSE-KMS with an S3 Bucket Key
- The bucket policy denies requests without TLS

## Solution

```bash
B=examprep-{{account}}-{{region}}-customer-files
aws s3api put-public-access-block --bucket $B --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --bucket $B --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket $B --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"aws:kms"},"BucketKeyEnabled":true}]}'
aws s3api put-bucket-policy --bucket $B --policy file://tls-only.json
```

With `aws:kms` and no key ID, S3 uses the AWS managed key `aws/s3`.

`tls-only.json`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyWithoutTLS",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::examprep-{{account}}-{{region}}-customer-files",
        "arn:aws:s3:::examprep-{{account}}-{{region}}-customer-files/*"
      ],
      "Condition": { "Bool": { "aws:SecureTransport": "false" } }
    }
  ]
}
```

Why it works: Block Public Access overrides any ACL or bucket policy that would make the bucket public, so a later mistake cannot expose it. Versioning keeps every version of an object; a delete only adds a delete marker. SSE-KMS adds a second permission check (the caller also needs to use the KMS key) and a CloudTrail record of key use; the Bucket Key lets S3 reuse a bucket-level data key instead of calling KMS for every object, which cuts KMS request costs. An explicit `Deny` always beats an `Allow`, so the TLS statement holds for every principal, the account's own administrators included.
