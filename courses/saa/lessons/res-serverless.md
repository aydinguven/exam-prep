---
id: res-serverless
title: "Serverless, containers and managed AI services"
domain: resilient
competency: res-serverless
order: 3
minutes: 24
---

## The idea

With Amazon EC2 you own the operating system, the patching and the scaling. The exam's phrase "least operational overhead" usually means giving some of that away. **AWS Lambda** runs a function per event: no servers, scaling per request, no charge when idle. **Containers** package an application with its dependencies, so it runs the same everywhere. AWS lets you choose an orchestrator (Amazon ECS or Amazon EKS) and who runs the hosts: you on EC2, or AWS with Fargate.

| Choose | When |
|---|---|
| Lambda | Short, event-driven work; irregular or spiky traffic; nothing to manage |
| Containers on Fargate | Long-running services or long jobs, any runtime, an existing application packaged as an image, no hosts to manage |
| Containers on EC2 | The same, plus a need for host access, special instance types or the use of Reserved Instances |
| EC2 without containers | Software that needs a full operating system or a licence tied to a host |

## AWS Lambda

| Property | Value |
|---|---|
| Maximum run time | The documentation now gives 30 minutes per invocation. It was 15 minutes for years, and the exam may still say so. Work that takes hours is never Lambda. |
| Memory | 128 MB to 10,240 MB; CPU grows with memory |
| Package | 250 MB unzipped including layers, or a container image up to 10 GB |
| Concurrency | 1,000 concurrent executions per Region by default, shared by all functions; the quota can be raised |
| Layers | Shared libraries or runtimes, up to five per function |

**Concurrency** is the number of invocations that run at the same moment. Requests above the limit are throttled.

| | Reserved concurrency | Provisioned concurrency |
|---|---|---|
| What it does | Sets aside a part of the account concurrency for one function, which is also that function's maximum | Keeps a number of execution environments initialised |
| Solves | One function starving the others; a function overloading a database | Cold starts on latency-sensitive functions |
| Cost | Free | Charged while configured |

How a function is invoked decides who retries:

| Invocation | Sources | On error |
|---|---|---|
| Synchronous | Amazon API Gateway, Application Load Balancer, direct calls | The caller gets the error and must retry |
| Asynchronous | Amazon S3, Amazon SNS, Amazon EventBridge | Lambda queues the event and retries twice. After that the event goes to an **on-failure destination** or a **dead-letter queue**, or is dropped. |
| Event source mapping | Amazon SQS, Kinesis, DynamoDB Streams, Amazon MSK, Amazon MQ | Lambda polls the source and invokes the function with batches. Failed SQS messages return to the queue; a failing stream batch is retried until it succeeds or expires. |

**Destinations** send a record of the invocation to an SQS queue, an SNS topic, a Lambda function or an EventBridge event bus, on success or on failure. A dead-letter queue (SQS or SNS) receives only the failed event, without details of the error. With an SQS event source, the dead-letter queue belongs to the source queue, not to the function.

**VPC access.** A function is not in your VPC by default. Attach it to private subnets to reach an Amazon RDS database or an ElastiCache cluster. An attached function has no public IP address. To reach the internet, it needs a route to a NAT gateway. To reach AWS services, it needs a NAT gateway or VPC endpoints. A public subnet does not help.

## Containers: ECS, EKS and Fargate

A **task definition** describes the containers (image, CPU, memory, ports, roles). A **task** is a running copy, and a **service** keeps a number of tasks running behind a load balancer and replaces failed ones.

| | Amazon ECS | Amazon EKS |
|---|---|---|
| What it is | The AWS orchestrator, with its own simple model | Managed Kubernetes, with a control plane that AWS runs |
| Choose when | New container workloads on AWS, least to learn and operate | The team already uses Kubernetes, has manifests or Helm charts, or wants portability to other clouds and on premises |

| | Fargate | EC2 launch type |
|---|---|---|
| Hosts | None for you. You pay per task for CPU and memory. | Your instances, in an Auto Scaling group that you patch and scale |
| Choose when | Least operational overhead | Privileged containers or host access, special instance types, Reserved Instances to use, steady large load at lowest price |

Both orchestrators run on both kinds of capacity. ECS Anywhere and EKS Anywhere extend them to your own servers.

- **Amazon ECR** is the private image registry, with image scanning, lifecycle policies and replication across Regions.
- The **task role** gives the application in the containers its AWS permissions, one role per task definition. The **task execution role** is for ECS itself: it pulls the image and writes logs. The instance role of an EC2 host is shared by every task on it.
- **Service auto scaling** changes the number of tasks with Application Auto Scaling: target tracking on CPU, memory or requests per target, step or scheduled. With the EC2 launch type the instances must scale too, through a capacity provider.

**You only need to know when to choose these two.** AWS Elastic Beanstalk takes code or a Docker image and builds the EC2 instances, load balancer and Auto Scaling group for you. You keep access to them. AWS App Runner turns source code or an image into a running web service, with nothing to configure. It is closed to new customers but may still appear as an option.

## Managed AI and application services

"Least operational overhead" also applies above the compute layer. When AWS has a service that already does the job, the exam prefers it to code that you train, host or operate yourself. For the AI services, match the input to the service:

| Input and task | Service |
|---|---|
| Scanned documents and forms: extract text, form fields and tables | Amazon Textract |
| Images and video: find objects, faces, text in a scene, unsafe content | Amazon Rekognition |
| Text that is already text: sentiment, entities, key phrases, language, personal data | Amazon Comprehend |
| Speech to text | Amazon Transcribe |
| Text to speech | Amazon Polly |
| Text from one language to another | Amazon Translate |
| A chatbot or voice bot | Amazon Lex |
| Build, train and host your own model | Amazon SageMaker AI |

The first seven need no machine learning skills, and they chain: Transcribe turns a call recording into text, then Comprehend finds its sentiment. SageMaker AI is the answer only when the scenario needs a custom model.

Other services to recognise:

| Service | What it is |
|---|---|
| AWS Amplify | Builds and hosts web and mobile applications, with the backend (sign-in, API, storage) set up for the developers |
| AWS Device Farm | Tests web and mobile apps on real phones, tablets and browsers |
| AWS Serverless Application Repository | A catalogue to find, deploy and publish ready-made serverless applications |
| Amazon EKS Distro | The Kubernetes distribution that Amazon EKS uses, for clusters that you run and support yourself |

## Migrating and microservice design

To move an application into containers: write a Dockerfile, push the image to ECR, define the task, run it as a service. The code changes only where it assumes a permanent host:

- **Stateless processes.** Session data goes to ElastiCache or DynamoDB, files to S3 or Amazon EFS. A task's local storage disappears with the task.
- **Configuration from outside** the image: environment variables, AWS Systems Manager Parameter Store, AWS Secrets Manager.
- **One service, one job, its own data store.** Services talk through APIs, queues and events, so each one scales and fails alone.

## Exam traps

- **Lambda for a job of several hours.** The time limit makes it the wrong choice. Use a Fargate task or AWS Batch, with Step Functions to orchestrate.
- **Reserved concurrency against cold starts.** It reserves and limits concurrency. It does not start execution environments in advance. That is provisioned concurrency.
- **A public subnet to give a VPC-attached function internet access.** The function has no public IP. It needs a NAT gateway.
- **A dead-letter queue on the function for a synchronous caller.** Destinations and function dead-letter queues apply to asynchronous invocations only.
- **Application permissions in the task execution role or the instance role.** They belong in the task role.
- **An EC2 Auto Scaling group to scale a Fargate service.** There are no instances. Scale the service's task count.
- **Rewriting an application as functions when the requirement is minimal code change.** Package it as a container.
- **SageMaker AI for a task that an AI service already does.** Training and hosting a model is the high-effort answer.
- **Rekognition or Comprehend for scanned forms.** Rekognition finds words in pictures and Comprehend needs text. Form fields and tables from documents are Textract.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "containers", "no servers or clusters to manage" | Fargate |
| "existing Kubernetes manifests", "open-source orchestration", "portable" | Amazon EKS |
| "consistently low latency", "cold start" | Provisioned concurrency |
| "must not exceed the database's connections", "must not consume all concurrency" | Reserved concurrency |
| "capture events that failed all retries" | On-failure destination or dead-letter queue |
| "function in a VPC cannot reach an external API" | NAT gateway |
| "each container needs different permissions" | ECS task roles |
| "migrate with minimal code changes", "runs longer than Lambda allows" | Containers on ECS with Fargate |
| "extract text and form data from scanned documents" | Amazon Textract |
| "sentiment of customer reviews", "find personal data in text" | Amazon Comprehend |
| "convert call recordings to text" | Amazon Transcribe |
| "no machine learning experience", "least effort" | A managed AI service, not SageMaker AI |

## Read more

- [Lambda quotas](https://docs.aws.amazon.com/lambda/latest/dg/gettingstarted-limits.html)
- [Understanding Lambda function scaling](https://docs.aws.amazon.com/lambda/latest/dg/lambda-concurrency.html)
- [Capturing records of Lambda asynchronous invocations](https://docs.aws.amazon.com/lambda/latest/dg/invocation-async-retain-records.html)
- [Amazon ECS launch types](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/launch_types.html)
- [Amazon ECS task IAM role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-iam-roles.html)
- [Automatically scale your Amazon ECS service](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-auto-scaling.html)
