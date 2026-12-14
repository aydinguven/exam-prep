---
id: cost-storage-01
title: Lifecycle rules for a log bucket
domain: cost
competency: cost-storage
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Free: the bucket stays empty, and lifecycle rules cost nothing until they move objects."
docs:
  - label: Managing the lifecycle of objects
    url: https://docs.aws.amazon.com/AmazonS3/latest/userguide/object-lifecycle-mgmt.html
  - label: Transitioning objects using Amazon S3 Lifecycle
    url: https://docs.aws.amazon.com/AmazonS3/latest/userguide/lifecycle-transition-general-considerations.html
---

## Task

Application logs land in `examprep-{{account}}-{{region}}-app-logs`. They are read often in the first month, rarely after that, kept a year for audits, and never needed after that. Setup created the bucket with versioning on and no lifecycle rules. Add lifecycle rules for the **whole bucket** so that:

1. Objects move to **S3 Standard-IA after 30 days** and to **S3 Glacier Flexible Retrieval after 90 days**.
2. Objects **expire after 365 days**.
3. Because the bucket is versioned, **noncurrent versions are deleted 30 days** after they become noncurrent.
4. **Incomplete multipart uploads are aborted after 7 days**.

## Hints

### Hint

S3 console, the bucket, *Management*, *Create lifecycle rule*. Choose *Apply to all objects in the bucket*, then the actions you need. One rule can hold all of them.

### Hint

In the API, Glacier Flexible Retrieval is the storage class `GLACIER` (Glacier Instant Retrieval is `GLACIER_IR`, Deep Archive is `DEEP_ARCHIVE`).

## Checks

- Objects move to Standard-IA at 30 days and Glacier Flexible Retrieval at 90
- Objects expire after 365 days
- Noncurrent versions are deleted after 30 days
- Incomplete multipart uploads are aborted after 7 days

## Solution

`lifecycle.json`:

```json
{
  "Rules": [
    {
      "ID": "logs",
      "Status": "Enabled",
      "Filter": {},
      "Transitions": [
        { "Days": 30, "StorageClass": "STANDARD_IA" },
        { "Days": 90, "StorageClass": "GLACIER" }
      ],
      "Expiration": { "Days": 365 },
      "NoncurrentVersionExpiration": { "NoncurrentDays": 30 },
      "AbortIncompleteMultipartUpload": { "DaysAfterInitiation": 7 }
    }
  ]
}
```

```bash
aws s3api put-bucket-lifecycle-configuration --bucket examprep-{{account}}-{{region}}-app-logs --lifecycle-configuration file://lifecycle.json
```

Why it works: lifecycle rules let S3 move and delete objects for you as they age, so you pay the cheaper storage class once the access pattern changes. Standard-IA charges less for storage but more per retrieval, and it always bills at least 30 days of storage. That is why objects must stay in Standard for 30 days before S3 moves them there. Glacier Flexible Retrieval is cheaper still, with retrievals that take minutes to hours. In a versioned bucket, expiring the current version only adds a delete marker: the old versions stay and keep costing money until a noncurrent-version rule removes them. Parts of uploads that never finished are invisible in the console but billed, which is why the abort rule is in every well-run bucket.
