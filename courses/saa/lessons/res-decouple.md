---
id: res-decouple
title: "Loose coupling: queues, topics, events, workflows and APIs"
domain: resilient
competency: res-decouple
order: 1
minutes: 22
---

## The idea

In a tightly coupled design, component A calls component B directly and waits. If B is slow or down, A fails too. **Loose coupling** puts a managed service between the two: A hands the work over and moves on, B takes it when it can. Each side can then fail and scale on its own.

Most questions ask you to pick the service in the middle:

| You need | Service |
|---|---|
| A buffer that holds work until a consumer takes it | Amazon Simple Queue Service (Amazon SQS) |
| One message pushed to many subscribers | Amazon Simple Notification Service (Amazon SNS) |
| Events routed by their content, from AWS services, SaaS partners or your applications | Amazon EventBridge |
| Several steps in a defined order, with retries, branches and waits | AWS Step Functions |
| A managed front door for HTTP or WebSocket clients | Amazon API Gateway |
| Data copied between a SaaS application (Salesforce, Slack) and AWS, on a schedule or on an event, with no code | Amazon AppFlow |

Loose coupling needs **stateless** components: a server that keeps no session or file of its own can be replaced or multiplied freely. State goes to a database, a cache or Amazon S3. In a multi-tier design, a load balancer sits between clients and the web tier, and a queue between the web tier and the workers.

## Amazon SQS: the buffer

Consumers **poll** the queue, process a message, then delete it.

| | Standard queue | FIFO queue (name ends in `.fifo`) |
|---|---|---|
| Delivery | At least once, duplicates possible | Exactly-once processing |
| Order | Best effort | Strict, within a **message group ID** |
| Throughput | Nearly unlimited | 300 API calls per second per action (3,000 messages with batches of 10), more in high throughput mode |

Settings the exam tests:

| Setting | What it does | Values |
|---|---|---|
| Visibility timeout | Hides a received message from other consumers. If it is not deleted in time, it reappears and is processed again. | Default 30 seconds, maximum 12 hours |
| Message retention | How long an unconsumed message is kept | Default 4 days, 1 minute to 14 days |
| Long polling | A receive call waits for messages instead of returning empty, which cuts cost | Up to 20 seconds |
| Delay queue | Hides every new message for a period | Up to 15 minutes |
| Dead-letter queue (DLQ) | Receives a message that was received `maxReceiveCount` times without being deleted | A FIFO queue needs a FIFO DLQ |

The maximum message size is 1 MiB (256 KB in older material). For larger payloads, store the object in S3 and send a pointer.

## Amazon SNS and Amazon EventBridge: publish and subscribe

SNS **pushes** each published message to every subscriber of the topic: SQS queues, AWS Lambda functions, HTTP(S) endpoints, Amazon Data Firehose, email, SMS and mobile push. SNS does not keep messages for later retrieval.

**Fan-out**: one SNS topic, one SQS queue per consuming service. Every service gets its own copy and works at its own speed. Services never share a queue, because a message in a queue goes to only one consumer.

- A **filter policy** on a subscription delivers only the messages whose attributes (or body) match.
- **FIFO topics** keep order and deduplicate. Their subscribers are SQS queues; they cannot deliver to email, SMS or HTTP(S) endpoints.

EventBridge receives events on an **event bus** (default for AWS services, custom for your applications, partner for SaaS sources). A **rule** matches events with an event pattern and sends them to up to five targets. EventBridge Scheduler invokes targets on a cron or rate schedule, or once.

**Amazon S3 Event Notifications** start a flow when an object is created or deleted. The bucket sends the event to an SNS topic, an SQS queue, a Lambda function or EventBridge. FIFO queues and FIFO topics are not supported as destinations. Send the events to EventBridge when you need richer filtering or other targets.

| Choose | When |
|---|---|
| SNS | Simple, high-volume fan-out to many subscribers; email, SMS or mobile push; FIFO ordering |
| EventBridge | Changes in AWS services ("an EC2 instance stopped"), SaaS partner events, routing on fields inside the event, schedules, archive and replay |

## Step Functions, Amazon MQ and Kinesis Data Streams

**Step Functions** runs a state machine: tasks in sequence or in parallel, choices, retries, error handling and waits. Use it when the alternative is one Lambda function calling the next.

| | Standard workflow | Express workflow |
|---|---|---|
| Maximum duration | One year | Five minutes |
| Execution | Exactly once | At least once (asynchronous) |
| Fits | Long-running processes, human approval, auditable history | High-volume, short event processing |

**Amazon MQ** is a managed Apache ActiveMQ or RabbitMQ broker. Choose it only for an existing application that uses standard APIs and protocols, such as JMS, AMQP, MQTT or STOMP. With Amazon MQ, that application can move to AWS without rewriting its messaging code. New applications use SQS and SNS.

**Amazon Kinesis Data Streams** against SQS, for clickstreams, logs and real-time analytics:

| | SQS | Kinesis Data Streams |
|---|---|---|
| A processed record | Is deleted | Stays until retention ends (24 hours by default, up to 365 days) |
| Several applications read the same data | No, they compete for messages | Yes |
| Replay | No | Yes |
| Order | FIFO queues only | Per shard, by partition key |

## Amazon API Gateway

| API type | Use it for |
|---|---|
| REST API | The full feature set: API keys and usage plans, caching, request validation, AWS WAF, private endpoints |
| HTTP API | A cheaper, faster proxy to Lambda or HTTP backends with JWT authorizers. No caching, no usage plans, no AWS WAF. |
| WebSocket API | Two-way, persistent connections: chat, live dashboards |

- **Throttling**: requests over the limit get `429 Too Many Requests`. The account limit per Region is 10,000 requests per second by default; you can set lower limits per stage and method.
- **Usage plans** tie API keys to a throttle rate and a quota. This is how you limit each customer or pricing tier. An API key identifies a client; it is not authentication.
- **Caching** (per stage) keeps responses for 300 seconds by default, 3,600 at most, and takes load off the backend.
- The integration timeout is 29 seconds by default. For a long job, queue the request or start a workflow and return at once.

## Exam traps

- **SNS alone when a consumer can be offline.** SNS retries, then gives up. For durable fan-out, subscribe SQS queues.
- **Standard queue when the scenario says "in order" or "exactly once".** That needs FIFO. Use a message group ID per customer or order, so that different groups are still processed in parallel.
- **FIFO as the fix for messages processed twice.** First check for a visibility timeout shorter than the processing time.
- **A delay queue or an Express workflow for long waits.** They stop at 15 minutes and five minutes. Waiting days for a person is a Standard workflow.
- **HTTP API when the scenario needs caching, usage plans or AWS WAF.** Those are REST API features.
- **SQS when several applications must read the same records or replay them.** That is Kinesis Data Streams.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "decouple", "spikes overload the database", "requests are lost" | SQS queue between the tiers |
| "processed in the order received", "no duplicates" | SQS FIFO queue with message group IDs |
| "messages that keep failing must be set aside" | Dead-letter queue |
| "several services must each receive every event" | SNS topic with one SQS queue per service |
| "state change of an AWS resource", "SaaS application events", "on a schedule" | EventBridge |
| "coordinate several Lambda functions", "manual approval" | Step Functions |
| "existing application uses JMS, AMQP or MQTT", "no code changes" | Amazon MQ |
| "limit each customer to a number of requests" | API Gateway usage plans and API keys |
| "process each file as soon as it is uploaded" | S3 Event Notification to Lambda or SQS |
| "copy data from Salesforce to S3 with no code" | Amazon AppFlow |

## Read more

- [Amazon SQS queue types](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-queue-types.html)
- [Fanout to Amazon SQS queues](https://docs.aws.amazon.com/sns/latest/dg/sns-sqs-as-subscriber.html)
- [What is Amazon EventBridge?](https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-what-is.html)
- [Choosing workflow type in Step Functions](https://docs.aws.amazon.com/step-functions/latest/dg/choosing-workflow-type.html)
- [Choose between REST APIs and HTTP APIs](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-vs-rest.html)
