---
id: res-decouple-01
title: A dead-letter queue for failed orders
domain: resilient
competency: res-decouple
host: aws
minutes: 10
difficulty: 1
kind: build
cost: "Practically free: SQS charges per request, not for a queue that exists, and this task makes a handful of requests."
docs:
  - label: Amazon SQS dead-letter queues
    url: https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-dead-letter-queues.html
  - label: Amazon SQS visibility timeout
    url: https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html
---

## Task

An order service reads from the SQS queue `examprep-orders`. Some messages make the consumer crash, so they come back again and again and block the workers. Setup created that queue and a second one, `examprep-orders-dlq`, both with default settings, in your lab Region. Configure the queues so that:

1. `examprep-orders-dlq` keeps messages for **14 days**, so there is time to look at failures.
2. `examprep-orders` has a **visibility timeout of 120 seconds**: processing an order can take up to a minute and a half.
3. A message that has been received **3 times** without being deleted moves from `examprep-orders` to `examprep-orders-dlq`.
4. `examprep-orders-dlq` accepts failed messages **only from `examprep-orders`**, not from any other queue.

## Hints

### Hint

In the SQS console, open a queue and choose **Edit**. Retention and visibility timeout are under *Configuration*; the dead-letter queue is under *Dead-letter queue* on the source queue; the last requirement is the *Redrive allow policy* of the dead-letter queue.

### Hint

Retention is set in seconds through the API: 14 days is 1209600 seconds. The redrive policy on the source queue names the dead-letter queue by its ARN and sets `maxReceiveCount`.

### Hint

The redrive allow policy uses `"redrivePermission": "byQueue"` with `"sourceQueueArns"` listing the source queue's ARN.

## Checks

- Queue examprep-orders-dlq keeps messages for 14 days
- Queue examprep-orders has a visibility timeout of 120 seconds
- examprep-orders moves a message to examprep-orders-dlq after 3 receives
- examprep-orders-dlq accepts failed messages only from examprep-orders

## Solution

In the console: open `examprep-orders-dlq`, **Edit**, set *Message retention period* to 14 days, and under *Redrive allow policy* choose *By queue* and select `examprep-orders`. Then open `examprep-orders`, **Edit**, set *Visibility timeout* to 2 minutes, enable *Dead-letter queue*, choose `examprep-orders-dlq` and set *Maximum receives* to 3.

With the AWS CLI:

```bash
aws sqs get-queue-url --queue-name examprep-orders-dlq
aws sqs set-queue-attributes --queue-url https://sqs.{{region}}.amazonaws.com/{{account}}/examprep-orders-dlq --attributes file://dlq.json
aws sqs set-queue-attributes --queue-url https://sqs.{{region}}.amazonaws.com/{{account}}/examprep-orders --attributes file://orders.json
```

`dlq.json`:

```json
{
  "MessageRetentionPeriod": "1209600",
  "RedriveAllowPolicy": "{\"redrivePermission\":\"byQueue\",\"sourceQueueArns\":[\"arn:aws:sqs:{{region}}:{{account}}:examprep-orders\"]}"
}
```

`orders.json`:

```json
{
  "VisibilityTimeout": "120",
  "RedrivePolicy": "{\"deadLetterTargetArn\":\"arn:aws:sqs:{{region}}:{{account}}:examprep-orders-dlq\",\"maxReceiveCount\":\"3\"}"
}
```

Why it works: a message that is received but not deleted becomes visible again after the visibility timeout and its receive count goes up. When the count passes `maxReceiveCount`, SQS moves it to the dead-letter queue instead of handing it out again, so one bad message no longer blocks the workers. The visibility timeout must be longer than the processing time, or a slow but healthy consumer gets its message taken away and processed twice. A dead-letter queue of a standard queue must itself be a standard queue in the same account and Region, and its retention should be longer than the source queue's, because the enqueue time of a message does not reset when it moves.
