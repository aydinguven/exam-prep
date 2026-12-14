---
id: res-decouple-02
title: Fan out order events to two queues
domain: resilient
competency: res-decouple
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Practically free: SNS and SQS charge per request, and nothing is published."
docs:
  - label: Fanout to Amazon SQS queues
    url: https://docs.aws.amazon.com/sns/latest/dg/sns-sqs-as-subscriber.html
  - label: Amazon SNS raw message delivery
    url: https://docs.aws.amazon.com/sns/latest/dg/sns-large-payload-raw-message-delivery.html
---

## Task

Every new order is published to the SNS topic `examprep-order-events`. The billing service and the shipping service each need their own copy, and each must be able to fall behind without losing messages. Setup created the topic and the queues `examprep-billing` and `examprep-shipping`. Connect them so that:

1. `examprep-billing` is **subscribed** to the topic, with **raw message delivery**, so it receives the order JSON itself instead of an SNS envelope.
2. `examprep-shipping` is subscribed the same way.
3. The **queue policy** of each queue lets the SNS service send messages to it, **only for this topic**.

## Hints

### Hint

In the SQS console, open a queue and choose *Subscribe to Amazon SNS topic*: the console adds the subscription and the queue policy in one step. Raw message delivery is then a setting of the subscription, in the SNS console.

### Hint

The queue policy allows the principal `sns.amazonaws.com` the action `sqs:SendMessage` on the queue ARN, with the condition `"ArnEquals": { "aws:SourceArn": "<topic ARN>" }`.

## Checks

- examprep-billing gets the topic's messages raw
- examprep-shipping gets the topic's messages raw
- Both queues accept messages from this topic only

## Solution

```bash
TOPIC=arn:aws:sns:{{region}}:{{account}}:examprep-order-events
for Q in billing shipping; do
  URL=$(aws sqs get-queue-url --queue-name examprep-$Q --query QueueUrl --output text)
  ARN=arn:aws:sqs:{{region}}:{{account}}:examprep-$Q
  POLICY='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"sns.amazonaws.com"},"Action":"sqs:SendMessage","Resource":"'$ARN'","Condition":{"ArnEquals":{"aws:SourceArn":"'$TOPIC'"}}}]}'
  aws sqs set-queue-attributes --queue-url $URL --attributes "{\"Policy\":$(echo "$POLICY" | jq -Rs .)}"
  aws sns subscribe --topic-arn $TOPIC --protocol sqs --notification-endpoint $ARN --attributes RawMessageDelivery=true
done
```

(`jq -Rs .` turns the policy into a JSON string, because `Policy` is a string attribute. In the console you paste the policy as it is.)

Why it works: SNS pushes every message to each subscriber at once. SQS stores each copy until its consumer is ready. That is the fan-out pattern. Billing and shipping are decoupled from the publisher and from each other, and a slow or broken consumer only makes its own queue longer. The queue policy is needed because SNS writes to the queue as a service principal. The `aws:SourceArn` condition stops other topics, including topics in other accounts, from using that permission. Raw delivery drops the SNS envelope (type, signature, topic ARN), so a consumer can parse the message as it was published.
