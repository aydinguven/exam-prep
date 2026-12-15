---
id: res-ha
title: High availability, Route 53 and monitoring
domain: resilient
competency: res-ha
order: 4
minutes: 19
---

## The idea

High availability means the workload keeps answering when one component fails. The method has three steps. Find every component that exists only once (a single point of failure). Run a second copy in a place that does not fail together with the first. Send traffic away from a failed copy automatically.

| Term | What it is | Use it for |
|---|---|---|
| Region | A geographic area with at least three Availability Zones | Data residency, latency, disaster recovery |
| Availability Zone (AZ) | One or more data centres with independent power and networking | The normal unit of redundancy |
| Local Zone | An extension of a Region in a large city | Very low latency to users in that city |
| Edge location | A point of presence for Amazon CloudFront, Amazon Route 53 and AWS Global Accelerator | Caching and network entry close to users |

**Durability**: stored data is not lost. **Availability**: you can reach it. Amazon S3 Standard is designed for 99.999999999% (11 nines) durability and 99.99% availability. A backup improves durability, not availability.

"Highly available" means at least two AZs. Add Regions only when the scenario names a Region failure, global users or a compliance rule.

## Remove single points of failure

| Layer | Single point of failure | Fix |
|---|---|---|
| Compute | One Amazon EC2 instance | Auto Scaling group across two or more AZs behind a load balancer |
| Outbound internet | One NAT gateway (it lives in one AZ) | One NAT gateway per AZ, each with its own route table |
| Storage | An Amazon EBS volume (one AZ), EFS One Zone, S3 One Zone-IA | Amazon EFS Regional file system (data across multiple AZs) or S3 (at least three AZs in the other storage classes) |
| Database | One DB instance | Multi-AZ, or Amazon Aurora with a replica in another AZ |

**Legacy applications that cannot be changed.** Some fixes work from the outside, without changing the application. An Auto Scaling group with a fixed size of 1 across several AZs replaces the instance in a healthy AZ. Move the data to EFS so that the new instance finds it. Amazon RDS Multi-AZ keeps the same endpoint after a failover. A load balancer gives clients one address that stays the same. EC2 automatic recovery restarts an instance on new hardware in the **same** AZ and keeps its ID and addresses. It handles a host failure, not an AZ failure.

**Quotas in a standby Region.** Service quotas apply per account and per Region. A standby Region may still have default quotas for EC2 vCPUs or AWS Lambda concurrency, and a failover then fails with limit or throttling errors. Request the primary Region's values there in advance (Service Quotas).

**Throttling and retries.** A service that is over its limit rejects calls with a throttling error. The AWS SDKs retry such calls with **exponential backoff**: each retry waits longer than the one before, so the clients do not all come back at the same moment. A retry is only safe when the operation is **idempotent**, which means that doing it twice gives the same result as doing it once.

## Relational databases: Multi-AZ, read replicas, Aurora

| Option | Replication | Standby readable | Failover | Purpose |
|---|---|---|---|---|
| RDS Multi-AZ DB instance | Synchronous, one standby in another AZ | No | Automatic, typically 60 to 120 seconds | Availability |
| RDS Multi-AZ DB cluster | One writer and two readable standbys in three AZs (MySQL and PostgreSQL only) | Yes | Automatic, typically under 35 seconds | Availability plus some read capacity |
| RDS read replica | Asynchronous, same or other Region | Yes | Manual promotion; it becomes a separate database with a new endpoint | Read scaling, cross-Region copy |
| Aurora cluster | Storage keeps six copies across three AZs; up to 15 Aurora Replicas share it | Yes (reader endpoint) | Automatic to a replica, typically under 60 seconds | Both |

Multi-AZ keeps the same endpoint after failover. In Aurora a promotion tier decides which replica is promoted first (0 is the highest priority). An Aurora cluster with no replica must create a new writer instance after a failure, which takes much longer.

**Amazon RDS Proxy** sits between the application and the database. It pools connections, which protects the database from thousands of short connections (typically from Lambda). During a failover it keeps client connections open and sends them to the new writer without waiting for DNS changes.

## Route 53 routing policies and health checks

| Policy | Route 53 answers with | Typical requirement |
|---|---|---|
| Simple | The one record, no health checks | One resource |
| Weighted | Records in the proportions you set | Send 10% to a new version |
| Latency | The Region with the lowest latency for the user | Performance with several Regions |
| Failover | The primary while its health check passes, otherwise the secondary | Active-passive |
| Geolocation | The record for the user's continent, country or US state | Legal or content rules by location; add a default record |
| Geoproximity | The closest resource, shifted by a bias you set | Move a share of traffic between locations |
| Multivalue answer | Up to eight healthy records chosen at random | Spreading with health checks; not a load balancer |
| IP-based | The record mapped to the client's CIDR block | You know your users' networks |

**Health checks** monitor an endpoint (every 30 seconds, or every 10 seconds at extra cost), other health checks, or a CloudWatch alarm. The checkers run on the public internet, so a private resource is checked through a CloudWatch alarm. Unhealthy records are left out of answers. Resolvers cache the old answer for the record's TTL, which limits failover speed.

**Alias or CNAME.** An alias record is a Route 53 extension. It points to an AWS resource (load balancer, CloudFront distribution, S3 website endpoint, API Gateway) or to another record in the zone. It works at the zone apex (`example.com`), queries to AWS resources are free, and it can evaluate the target's health. A CNAME cannot exist at the zone apex.

**Amazon Application Recovery Controller (ARC)** was formerly called Route 53 Application Recovery Controller. It offers routing controls (reliable manual switches for Region failover), readiness checks, and zonal shift, which moves traffic away from an AZ that has problems.

## Monitoring and automation

A design can only react to a failure that something detects. **Amazon CloudWatch** is the monitoring service for almost everything on AWS.

| CloudWatch part | What to know |
|---|---|
| Metrics | Services publish them on their own. Amazon EC2 sends them in 5-minute periods at no charge (basic monitoring) or in 1-minute periods for a charge (detailed monitoring). Your own custom metrics can go down to 1-second resolution |
| CloudWatch agent | Runs inside EC2 instances and on-premises servers and sends metrics and logs. EC2 itself publishes no memory or disk-space metric, so those need the agent |
| Alarms | Watch one metric against a threshold. States: `OK`, `ALARM`, `INSUFFICIENT_DATA`. An alarm can notify an Amazon SNS topic, start an EC2 Auto Scaling action, or stop, terminate, reboot or recover an EC2 instance. A composite alarm combines the states of other alarms, which cuts noise |
| Logs | A log group keeps its data forever unless you set a retention period. A **metric filter** turns a pattern in the logs (for example the word `ERROR`) into a metric that an alarm can watch. A **subscription filter** streams log events to AWS Lambda, Amazon Kinesis Data Streams, Amazon Data Firehose or Amazon OpenSearch Service. Logs Insights is for interactive queries |

CloudWatch tells you that something is wrong. Other tools answer other questions:

| Tool | Answers |
|---|---|
| AWS X-Ray | Which downstream call is slow or failing? It traces single requests through the services they touch |
| AWS Health Dashboard | Is the problem at AWS? It shows public events for all customers and account-specific events for your own resources. Events can go to Amazon EventBridge to notify people or start automation |
| AWS CloudTrail | Who changed something? (See the lesson on protecting applications) |
| Amazon Managed Service for Prometheus | Prometheus-compatible metrics for containers, queried with PromQL. For teams that already use Prometheus |
| Amazon Managed Grafana | Managed Grafana dashboards over CloudWatch, Prometheus and other sources |

**Integrity through automation.** Immutable infrastructure means you never change a running server. Instead you build a new Amazon Machine Image (AMI), launch new instances and terminate the old ones. This way, servers cannot slowly become different from each other. **AWS CloudFormation** describes a whole stack as a template, so the same environment can be created again in another account or Region.

| CloudFormation feature | Use |
|---|---|
| Change set | Preview what an update will change before you apply it |
| Drift detection | Find resources that someone changed outside CloudFormation |
| StackSets | Create, update or delete stacks in many accounts and Regions in one operation |
| `DeletionPolicy` | `Retain` keeps a resource, `Snapshot` takes a final snapshot, when its stack is deleted. Use it for databases and volumes |

AWS Proton offered platform templates for container and serverless deployments. AWS ended support for it in October 2026, but the exam guide still lists it.

## Exam traps

- **A read replica as the high-availability answer.** It is asynchronous and promotion is manual. "Automatic failover" means Multi-AZ or Aurora.
- **Reading from the standby of a Multi-AZ DB instance.** Only the Multi-AZ DB cluster has readable standbys.
- **One NAT gateway for all AZs.** If its AZ fails, the private subnets of the other AZs lose outbound access.
- **CNAME for the bare domain.** Not allowed at the zone apex. Use an alias.
- **Latency routing for a legal requirement.** It can send a user to any Region. A rule about where users are served from is geolocation.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "automatic failover", "no application changes" for RDS | Multi-AZ deployment |
| "too many connections", Lambda with a relational database | RDS Proxy |
| "domain apex" | Alias record |
| "active-passive" | Failover routing with a health check |
| "users in country X must be served from..." | Geolocation routing |
| "which service causes the latency", "trace requests" | AWS X-Ray |
| "limit exceeded" during a failover test | Service quotas in the standby Region |
| "alarm when the word ERROR appears in the application log" | CloudWatch Logs metric filter with an alarm |
| "monitor memory" or "disk space" of EC2 instances | CloudWatch agent |
| "be notified of AWS events that affect our resources" | AWS Health Dashboard with EventBridge |
| "resources were changed by hand and no longer match the template" | CloudFormation drift detection |
| "deploy the same stack to all accounts and Regions" | CloudFormation StackSets |
| "application cannot be modified", single instance | Auto Scaling group of one across AZs, data on EFS |

## Read more

- [Regions and Availability Zones](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.RegionsAndAvailabilityZones.html)
- [Multi-AZ DB instance deployments for Amazon RDS](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZSingleStandby.html)
- [High availability for Amazon Aurora](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/Concepts.AuroraHighAvailability.html)
- [Choosing a routing policy](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/routing-policy.html)
- [Choosing between alias and non-alias records](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html)
- [Amazon RDS Proxy](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/rds-proxy.html)
