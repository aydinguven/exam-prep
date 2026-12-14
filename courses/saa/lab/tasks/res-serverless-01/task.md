---
id: res-serverless-01
title: A Lambda worker for a job queue
domain: resilient
competency: res-serverless
host: aws
minutes: 20
difficulty: 3
kind: build
cost: "Practically free: Lambda and SQS charge per request and per run, and with an empty queue the function does not run. An SQS trigger polls the queue, which costs a few cents a month at most; reset the task when you are done."
docs:
  - label: Using Lambda with Amazon SQS
    url: https://docs.aws.amazon.com/lambda/latest/dg/with-sqs.html
  - label: Configuring reserved concurrency for a function
    url: https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html
---

## Task

The function `examprep-jobs-worker` (Python, timeout 30 seconds) must process the messages of the queue `examprep-jobs`. Setup created both, and the function's execution role `examprep-jobs-worker`, which so far may only write logs. Connect them so that:

1. The queue **triggers** the function with a **batch size of 10**, and the trigger is enabled.
2. The function's role may **receive and delete** messages of `examprep-jobs` and **read its attributes**, which the trigger needs.
3. The function has a **reserved concurrency of 5**: it never takes more than 5 concurrent executions from the account, so it cannot overload the database behind it.
4. The queue's **visibility timeout is at least 6 times the function timeout**, as AWS recommends for an SQS trigger.

## Hints

### Hint

The role first: in IAM, attach the AWS managed policy `AWSLambdaSQSQueueExecutionRole` to the role, or add an inline policy with the three SQS actions on the queue ARN. Lambda checks the role when you create the trigger.

### Hint

Lambda console, the function: *Add trigger*, *SQS*, choose the queue and set the batch size. Reserved concurrency is under *Configuration*, *Concurrency*.

### Hint

The function timeout is 30 seconds, so the queue needs a visibility timeout of 180 seconds or more.

## Checks

- examprep-jobs triggers the function with batch size 10
- The role may receive and delete messages of examprep-jobs
- The function has a reserved concurrency of 5
- The queue's visibility timeout is at least 6 times the function timeout

## Solution

```bash
aws iam attach-role-policy --role-name examprep-jobs-worker --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaSQSQueueExecutionRole
URL=$(aws sqs get-queue-url --queue-name examprep-jobs --query QueueUrl --output text)
aws sqs set-queue-attributes --queue-url $URL --attributes VisibilityTimeout=180
aws lambda put-function-concurrency --function-name examprep-jobs-worker --reserved-concurrent-executions 5
aws lambda create-event-source-mapping --function-name examprep-jobs-worker --event-source-arn arn:aws:sqs:{{region}}:{{account}}:examprep-jobs --batch-size 10
```

If the last command says the role has no permission, wait a few seconds for IAM and run it again.

Why it works: for an SQS trigger, Lambda polls the queue for you with the function's own role, which is why the role needs `sqs:ReceiveMessage`, `sqs:DeleteMessage` and `sqs:GetQueueAttributes`. Lambda deletes a batch when the function returns without error; if it fails, the messages become visible again after the visibility timeout. Suppose the visibility timeout were shorter than the function's run time (plus Lambda's retries of throttled batches). Then SQS would hand the same message to a second invocation while the first is still working on it. That is why AWS recommends at least six times the function timeout. Reserved concurrency both guarantees and caps the function's share of the account's concurrency. The cap protects the systems behind the function. Meanwhile, the queue simply holds the work until there is capacity.
