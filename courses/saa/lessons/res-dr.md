---
id: res-dr
title: Disaster recovery
domain: resilient
competency: res-dr
order: 5
minutes: 14
---

## The idea

High availability handles the failure of a component or an Availability Zone (AZ). Disaster recovery (DR) handles the rest: the loss of a Region or data centre, deleted or corrupted data, ransomware. The plan is a copy of the data and a way to run the workload somewhere else.

Two numbers from the business decide the design:

- **Recovery point objective (RPO)**: how much data you may lose, measured as time. An RPO of 15 minutes means the newest copy in the recovery site may be at most 15 minutes old. RPO depends on how often you back up, or on how far behind the replication runs.
- **Recovery time objective (RTO)**: how long the workload may be down. RTO is set by how much is already running in the recovery site and how automated the switch is.

Smaller numbers cost more. The exam gives you the two numbers and a cost phrase, and the answer is the cheapest strategy that still meets both.

## The four strategies

| Strategy | In the recovery Region before the disaster | Typical RPO and RTO | Cost |
|---|---|---|---|
| Backup and restore | Backups only. Infrastructure is created after the event, from AWS CloudFormation templates and Amazon Machine Images (AMIs) | Hours | Lowest |
| Pilot light | Data is replicated live (database replica, replicated storage). Servers are defined but switched off or not launched | Tens of minutes | Low |
| Warm standby | A complete, working copy of the workload at reduced size. It can take traffic at once and is scaled out after failover | Minutes | Medium |
| Multi-site active-active | Full capacity in two or more Regions, all serving users | Near zero | Highest |

The pair that gets confused is pilot light and warm standby. Both replicate data continuously. A pilot light **cannot serve requests** until you start and scale the application tier. A warm standby already **runs every tier** and only needs more capacity. "A scaled-down but fully functional copy" is warm standby. "Only the database is running" or "core services only" is pilot light.

Active-passive designs (the first three) need a switch. Amazon Route 53 failover routing with a health check on the primary does it automatically. Active-active uses latency or weighted routing with health checks, or AWS Global Accelerator, and needs a data layer that accepts writes in more than one Region.

With any strategy, define the infrastructure as code. CloudFormation (StackSets for several Regions and accounts) creates the same network, load balancers and Auto Scaling groups in the recovery Region. AMIs are Regional, so copy them there, and encrypt copied snapshots with an AWS KMS key of the destination Region.

## Backups and copies

| Tool | What it does for DR |
|---|---|
| AWS Backup | One place for backup plans (schedule, retention, lifecycle to cold storage) across Amazon EBS, EC2, RDS, Aurora, DynamoDB, EFS, FSx, S3 and more. Selects resources by tag. Copies recovery points to another Region and another account. With AWS Organizations, backup policies apply to all accounts. **Vault Lock** in compliance mode makes backups undeletable until retention ends, even for the root user |
| EBS snapshots | Incremental, stored Regionally. Copy to another Region manually or with Amazon Data Lifecycle Manager |
| RDS automated backups | Daily snapshot plus transaction logs, point-in-time recovery inside the retention period (up to 35 days). **Cross-Region automated backup replication** sends snapshots and logs to a second Region so that point-in-time restore works there |
| DynamoDB point-in-time recovery (PITR) | Continuous backups, restore to any second of the last 35 days (the period is configurable from 1 to 35 days). The restore creates a **new table** |
| Amazon S3 Versioning | Earlier versions survive overwrites and deletes. Required for replication |

A restore always creates a new resource (DB instance, table, volume). Count that time in the RTO.

## Replication across Regions

| Service | Feature | Properties to remember |
|---|---|---|
| S3 | Cross-Region Replication (CRR) | Asynchronous. Versioning on both buckets. Replicates new objects only; existing objects need S3 Batch Replication. Delete markers are not replicated unless you enable it, and deletions of a specific version are never replicated |
| S3 | Replication Time Control (S3 RTC) | Adds a commitment: 99.9% of objects replicated within 15 minutes, with replication metrics and events |
| Amazon Aurora | Aurora Global Database | One primary Region for writes, up to 10 read-only secondary Regions. Storage-level replication, RPO typically measured in seconds, RTO in the order of minutes. Switchover (planned, no data loss) or failover (unplanned) |
| Amazon RDS | Cross-Region read replica | Asynchronous. A running instance you can read from and promote manually. Faster recovery than restoring a backup, and more expensive |
| Amazon DynamoDB | Global tables | Multi-Region and multi-active: every replica accepts writes. Eventual consistency between Regions by default, with last writer wins on conflicts |
| Servers (on premises or cloud) | AWS Elastic Disaster Recovery | Continuous block-level replication of whole servers into a low-cost staging area. Launches recovery instances within minutes, at the latest state or an earlier point in time. Non-disruptive drills, failback supported |

RDS cross-Region choices, from cheapest and slowest to fastest: backup replication (you restore first), a read replica (you promote it), and Aurora Global Database (fastest, and managed for you).

AWS Elastic Disaster Recovery fits servers (physical, VMware, other clouds, or EC2 in another Region) that need an RPO of seconds and an RTO of minutes. It needs no running duplicate. AWS Application Migration Service (the documentation now calls it AWS Transform MGN) uses similar replication but is for moving servers to AWS once, as they are. Before such a move, AWS Application Discovery Service collects the inventory, utilisation and network connections of on-premises servers, with an agentless collector for VMware or an agent on each server. It is closed to new customers but still on the exam guide.

## Test the recovery

A plan that has never been run is a guess. Run drills on a schedule. Restore backups to check that they work (AWS Backup can run restore tests automatically). Fail over to the recovery Region. Measure the real RPO and RTO against the objectives. Elastic Disaster Recovery and Aurora Global Database switchover allow drills without harming production.

## Exam traps

- **Replication as a backup.** Replication copies deletes and corrupted writes within seconds. Protection against "an administrator deleted" or "a bug corrupted" needs point-in-time recovery, versioning or backups.
- **Multi-AZ as DR for a Region failure.** All AZs are in one Region.
- **Aurora Global Database for writes in two Regions.** Only the primary Region accepts writes. Local writes everywhere means DynamoDB global tables.
- **Warm standby when the cost phrase says lowest and the RTO allows hours.** That is backup and restore.
- **Plain CRR for "must be replicated within 15 minutes".** Without S3 RTC there is no time commitment.
- **Backups in the same account and Region only.** A compromised account or lost Region takes them too. Copy across Regions, and across accounts for ransomware scenarios.
- **Expecting PITR to restore in place.** DynamoDB and RDS restore to a new table or instance, and the application must be pointed at it.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "can lose at most N minutes of data" | RPO |
| "must be running again within N hours" | RTO |
| "lowest cost", "RTO of 24 hours" | Backup and restore |
| "core database replicated, application servers started only in a disaster" | Pilot light |
| "scaled-down but fully functional environment" | Warm standby |
| "central backup policy across services and accounts" | AWS Backup |
| "backups must not be deletable by anyone" | AWS Backup Vault Lock, compliance mode |
| "restore the table to its state before the faulty deployment" | DynamoDB PITR |
| "replicate on-premises servers, recover in minutes" | AWS Elastic Disaster Recovery |
| "move servers to AWS as they are" (lift and shift) | AWS Application Migration Service |
| "inventory on-premises servers and their dependencies before a migration" | AWS Application Discovery Service |
| "relational database, cross-Region, RPO of seconds" | Aurora Global Database |
| "replicated within 15 minutes" for S3 | CRR with S3 RTC |

## Read more

- [Disaster recovery options in the cloud](https://docs.aws.amazon.com/whitepapers/latest/disaster-recovery-workloads-on-aws/disaster-recovery-options-in-the-cloud.html)
- [What is AWS Backup?](https://docs.aws.amazon.com/aws-backup/latest/devguide/whatisbackup.html)
- [Using Amazon Aurora Global Database](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-global-database.html)
- [Replicating automated backups to another AWS Region](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_ReplicateBackups.html)
- [Replicating objects within and across Regions](https://docs.aws.amazon.com/AmazonS3/latest/userguide/replication.html)
- [What is AWS Elastic Disaster Recovery?](https://docs.aws.amazon.com/drs/latest/userguide/what-is-drs.html)
