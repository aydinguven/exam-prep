---
id: gov-security-02
title: Least privilege for a chat application
domain: gov
competency: gov-security
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Free: IAM roles cost nothing, and no model is called."
docs:
  - label: Identity-based policy examples for Amazon Bedrock
    url: https://docs.aws.amazon.com/bedrock/latest/userguide/security_iam_id-based-policy-examples.html
  - label: Actions, resources, and condition keys for Amazon Bedrock
    url: https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonbedrock.html
---

## Task

A chat application runs as the Lambda function role `examprep-chat-app`. It calls one foundation model, Amazon Nova Micro (`amazon.nova-micro-v1:0`), in your lab Region, both with and without streaming. Setup created the role with no permissions. Give it exactly that and nothing more:

1. The role may call **`bedrock:InvokeModel`** and **`bedrock:InvokeModelWithResponseStream`** on the foundation model `amazon.nova-micro-v1:0` in {{region}}.
2. It may **not** invoke any other model.
3. It may **not** do anything else in Bedrock: no guardrail changes, no customization jobs, no logging changes.

## Hints

### Hint

The ARN of a foundation model has no account ID: `arn:aws:bedrock:REGION::foundation-model/MODEL-ID`.

### Hint

One inline policy with one `Allow` statement, two actions and one resource is enough. Avoid `bedrock:*` and `"Resource": "*"`.

## Checks

- The role may invoke Nova Micro, with and without streaming
- The role may not invoke any other model
- The role may do nothing else in Bedrock

## Solution

```bash
aws iam put-role-policy --role-name examprep-chat-app --policy-name invoke-nova-micro --policy-document '{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"],
    "Resource": "arn:aws:bedrock:{{region}}::foundation-model/amazon.nova-micro-v1:0"
  }]
}'
```

Why it works: least privilege means each identity gets only the actions and resources its job needs, so a bug or a stolen credential can do as little harm as possible. Bedrock actions can be limited to single models by ARN. In a real application, calls that go through a cross-Region inference profile also need the profile's ARN and the model in each Region the profile routes to, so check the model's page for the IDs it accepts. The Converse API uses the same two actions: `Converse` is authorized as `bedrock:InvokeModel` and `ConverseStream` as `bedrock:InvokeModelWithResponseStream`.
