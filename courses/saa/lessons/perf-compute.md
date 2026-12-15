---
id: perf-compute
title: "Compute: EC2 instance types, placement, scaling metrics and Lambda sizing"
domain: performing
competency: perf-compute
order: 2
minutes: 14
---

## The idea

Match the workload to the resource that limits it. A video encoder is limited by CPU, an in-memory cache by RAM, a NoSQL node by local disk I/O, a simulation by the network between nodes. Pick the instance family, placement and scaling signal for that one limit. Then ask whether you need servers at all. Short event-driven work fits AWS Lambda. Containers without host management fit AWS Fargate. A queue of long jobs fits AWS Batch.

A design scales well when each part can grow on its own, driven by a metric that follows its load.

## EC2 instance families

| Family | Letters | Limit it addresses | Typical workloads |
|---|---|---|---|
| General purpose | M, T | Balanced CPU, memory and network | Web and application servers, small databases, development |
| Compute optimized | C | CPU | Batch processing, media transcoding, high-traffic web servers, scientific modeling, game servers |
| Memory optimized | R, X, z, high memory (U) | RAM | In-memory databases and caches, SAP HANA, real-time analytics on large datasets |
| Storage optimized | I, D | Local disk: I for random IOPS on NVMe, D for dense sequential HDD | NoSQL databases, data warehousing, distributed file systems |
| Accelerated computing | P, G, and others | GPU or other accelerators | Machine learning training and inference, graphics rendering |

**Burstable T instances** have a baseline CPU level and earn CPU credits while they run below it. They spend credits to burst above it. In standard mode an instance with no credits is held to the baseline. In unlimited mode it keeps bursting and you pay for the surplus credits. T instances suit workloads with low average CPU and short peaks. A workload that needs high CPU all the time belongs on M or C.

## Placement groups and network performance

| Strategy | What it does | Limits | Use it for |
|---|---|---|---|
| Cluster | Packs instances close together in one Availability Zone | Cannot span zones; one hardware failure can affect many instances | Lowest latency and highest throughput between nodes: HPC, tightly coupled jobs |
| Spread | Puts each instance on distinct hardware | Seven running instances per Availability Zone per group | A small number of critical instances that must not fail together |
| Partition | Divides the group into partitions, each on its own racks | Seven partitions per Availability Zone; many instances per partition | Large distributed and replicated systems: HDFS, HBase, Cassandra |

**Enhanced networking** with the Elastic Network Adapter (ENA) uses SR-IOV for higher I/O performance and lower CPU use, at no extra charge. All Nitro-based instances use it.

**Elastic Fabric Adapter (EFA)** is an ENA with an added OS-bypass path for HPC and machine learning applications that use MPI or NCCL. The usual HPC answer combines a cluster placement group, EFA and Amazon FSx for Lustre.

## Managed and serverless compute

| Service | You provide | Sizing | Fits | Does not fit |
|---|---|---|---|---|
| AWS Lambda | A function | Memory from 128 MB to 10,240 MB; CPU is allocated in proportion to memory | Event-driven work that finishes in minutes, spiky or rare traffic | Jobs that run for hours |
| AWS Fargate | A container image | CPU and memory per task, chosen from fixed combinations starting at 0.25 vCPU | Containers on Amazon ECS or Amazon EKS without managing hosts; long-running services | Workloads that need control of the host or special instance hardware |
| AWS Batch | A containerized job and a job queue | You state vCPU and memory per job; Batch provisions EC2, Spot or Fargate capacity | Many batch jobs of any length, queued and scheduled | Request and response services |
| Amazon EMR | Spark, Hadoop, Hive or Presto code | Cluster of EC2 instances (or serverless, or on EKS) | Big data processing with open-source frameworks | Simple scheduled scripts |

Lambda sizing has one setting: memory. There is no CPU setting. To give a CPU-bound function more CPU, raise its memory. Because the function finishes sooner, a higher memory setting can cost the same or less. Lambda also has a maximum timeout. The exam has long used 15 minutes. The documentation now lists a higher maximum (30 minutes). Either way, work measured in hours goes to Batch, Fargate, EC2 or AWS Step Functions orchestration.

## Scaling signals and decoupling

Choose the metric that rises and falls with the load on the tier you scale.

| Workload | Good scaling signal | Why |
|---|---|---|
| CPU-bound web or application tier | Average CPU utilization | Follows the work done per instance |
| Tier behind an Application Load Balancer | Request count per target | Follows demand directly, also when CPU is not the limit |
| Workers that read an Amazon SQS queue | Backlog per instance (queue depth divided by running workers) | CPU of idle workers says nothing about waiting messages |
| Memory-bound application | Memory utilization from the CloudWatch agent | EC2 does not publish memory metrics by default |

Decoupling makes independent scaling possible. With a queue between a front end and its workers, each tier scales on its own signal and a burst fills the queue without overloading the workers. Use Amazon Simple Notification Service (Amazon SNS) when one event must reach several consumers (publish/subscribe). Keep instances stateless, with sessions in Amazon ElastiCache or Amazon DynamoDB, so any instance can be added or removed.

## Compute close to users or on premises

| Option | Where it runs | Pick it when |
|---|---|---|
| AWS Outposts | AWS-managed racks or servers in your own data center | Data must stay on premises, or on-premises systems need very low latency, with the same AWS APIs |
| AWS Local Zones | AWS infrastructure in a metropolitan area, an extension of a Region | End users or a data center in one city need low latency |
| AWS Wavelength | AWS infrastructure inside a telecom carrier's network | Mobile and 5G devices need very low latency |

**VMware Cloud on AWS** goes the other way: it runs the VMware software-defined data center on Amazon EC2 bare metal hardware. Existing VMware virtual machines move to AWS as they are, and the team keeps its VMware tools. It is sold through Broadcom today, not by AWS, and is still on the exam guide.

## Exam traps

- **A T instance for steady high CPU.** It runs out of credits (standard) or costs more than a C instance (unlimited).
- **A spread placement group for a 40-node cluster in one zone.** Spread allows seven instances per zone. Large replicated systems use partition.
- **Raising Lambda timeout to fix a slow CPU-bound function.** More memory gives more CPU. A timeout only decides when the function is stopped.
- **Scaling SQS workers on CPU.** Scale on the backlog per instance.
- **Scaling on memory with default metrics.** The metric does not exist until the CloudWatch agent publishes it.
- **Lambda for a multi-hour batch job.** Use AWS Batch or a container task.
- **Local Zones for "data must not leave our building".** That is Outposts. A Local Zone is still an AWS site.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "tightly coupled", "node-to-node latency", "MPI" | Cluster placement group with EFA |
| "Hadoop or Cassandra; limit correlated rack failures" | Partition placement group |
| "low average CPU with occasional spikes" | Burstable T instance |
| "thousands of batch jobs, no servers to manage" | AWS Batch (with Fargate or Spot) |
| "function is CPU-bound and slow" | Increase Lambda memory |
| "workers fall behind when the queue grows" | Scale on backlog per instance |
| "must run in the company data center with AWS APIs" | AWS Outposts |
| "5G mobile application, ultra-low latency" | AWS Wavelength |
| "move VMware virtual machines to AWS and keep the VMware tools" | VMware Cloud on AWS |

## Read more

- [Amazon EC2 instance types](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-types.html)
- [Burstable performance instances](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/burstable-performance-instances.html)
- [Placement strategies for placement groups](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/placement-strategies.html)
- [Elastic Fabric Adapter](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/efa.html)
- [Configure Lambda function memory](https://docs.aws.amazon.com/lambda/latest/dg/configuration-memory.html)
- [Scaling policy based on Amazon SQS](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-using-sqs-queue.html)
