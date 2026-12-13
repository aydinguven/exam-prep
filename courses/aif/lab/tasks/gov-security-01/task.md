---
id: gov-security-01
title: Log every model invocation to S3
domain: gov
competency: gov-security
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Practically free: the setting itself costs nothing, and S3 stores only the logs of calls you make. No model is called in this task."
docs:
  - label: Monitor model invocation using CloudWatch Logs and Amazon S3
    url: https://docs.aws.amazon.com/bedrock/latest/userguide/model-invocation-logging.html
---

## Task

Your compliance team wants a record of every prompt and every answer of the foundation models used in this account, in Amazon S3. Setup created the bucket `examprep-{{account}}-{{region}}-bedrock-logs`. Set up the logging so that:

1. The **bucket policy** lets the Amazon Bedrock service write log objects under the prefix `invocations/`, and **only on behalf of this account** (so another account's Bedrock cannot write to your bucket).
2. **Model invocation logging** in your lab Region delivers to that bucket with the key prefix **`invocations`**.
3. It logs **text** data. Image, embedding and video data are **not** logged, to keep the logs small.

If your account already has model invocation logging set up in this Region, Setup stops and tells you: this task would replace your setting.

## Hints

### Hint

Amazon Bedrock console, *Settings*, *Model invocation logging*. Choose *S3 only*, the bucket, and the prefix. The console can add the bucket policy for you, but write it yourself here: that is the point of the task.

### Hint

Bedrock writes objects under `<prefix>/AWSLogs/<account>/BedrockModelInvocationLogs/`. The policy allows the principal `bedrock.amazonaws.com` the action `s3:PutObject` there, with the conditions `aws:SourceAccount` (your account) and `aws:SourceArn` (`arn:aws:bedrock:{{region}}:{{account}}:*`).

## Checks

- The bucket policy lets Bedrock write logs for this account only
- Invocation logging delivers to the bucket under invocations
- Text is logged; images, embeddings and video are not

## Solution

`policy.json`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AmazonBedrockLogsWrite",
      "Effect": "Allow",
      "Principal": { "Service": "bedrock.amazonaws.com" },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::examprep-{{account}}-{{region}}-bedrock-logs/invocations/AWSLogs/{{account}}/BedrockModelInvocationLogs/*",
      "Condition": {
        "StringEquals": { "aws:SourceAccount": "{{account}}" },
        "ArnLike": { "aws:SourceArn": "arn:aws:bedrock:{{region}}:{{account}}:*" }
      }
    }
  ]
}
```

```bash
aws s3api put-bucket-policy --bucket examprep-{{account}}-{{region}}-bedrock-logs --policy file://policy.json
aws bedrock put-model-invocation-logging-configuration --logging-config '{"s3Config":{"bucketName":"examprep-{{account}}-{{region}}-bedrock-logs","keyPrefix":"invocations"},"textDataDeliveryEnabled":true,"imageDataDeliveryEnabled":false,"embeddingDataDeliveryEnabled":false,"videoDataDeliveryEnabled":false}'
```

Why it works: model invocation logging is off by default and is set per Region. Once on, Bedrock writes the request and response of every invocation in the Region (with the caller's identity and the model ID) to CloudWatch Logs, S3 or both. That is the record an auditor asks for, and the data to review for misuse or leaked sensitive information. CloudTrail is a different record: it shows **that** an API call was made and by whom, not the prompt and the answer. The bucket policy is a resource policy for a service principal; the `aws:SourceAccount` and `aws:SourceArn` conditions prevent the *confused deputy* problem, where another account tricks the service into writing to your bucket.
