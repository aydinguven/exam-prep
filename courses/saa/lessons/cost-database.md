---
id: cost-database
title: Database cost
domain: cost
competency: cost-database
order: 3
minutes: 13
---

## The idea

A database bill has four lines: **compute** (instance hours or request units), **storage**, **backups**, and for commercial engines the **licence**. A provisioned database is billed for the hours it exists, used or not. So the first question in any scenario is the shape of the load:

- Steady and predictable: provision it, then commit to it.
- Spiky, intermittent or unknown: pay per request or let capacity scale down.
- Used only part of the time: stop it, pause it, or make it serverless.

The second question: is the database doing work that something cheaper could do? For example, a cache for repeated reads, Amazon S3 for old data, or a purpose-built store for a special data shape.

## Capacity models

**Amazon DynamoDB**

| Choice | Billing | Use it when |
|---|---|---|
| On-demand mode | Per read and write request | New, spiky or unpredictable traffic; tables that sit idle |
| Provisioned mode with auto scaling | Capacity units per hour, adjusted between a minimum and maximum | Predictable traffic that changes gradually |
| Reserved capacity | One-year or three-year commitment on provisioned capacity | Steady baseline. Not available for on-demand mode or the Standard-IA table class |
| Standard-IA table class | Lower storage price, higher read and write price | Storage is the dominant cost: logs, order history, rarely read items |
| Time to Live (TTL) | Expired items are deleted without consuming write capacity | Sessions, events and other data with an end date |

TTL deletes items within a few days of expiry, not at the exact second.

**Relational databases**

| Choice | What it saves | Limits to know |
|---|---|---|
| Amazon Aurora Serverless v2 | Capacity follows load in small steps; recent versions can scale to zero when idle | Per unit of capacity it costs more than a busy provisioned instance |
| Amazon RDS reserved DB instances | Discount for a one-year or three-year term; No Upfront, Partial Upfront or All Upfront | A billing discount tied to engine, instance class, Region and deployment type |
| Stopping an RDS DB instance or Aurora cluster | No instance hours while stopped | Starts again automatically after **seven days**. Storage and backups are still billed. An instance that has a read replica, or is one, cannot be stopped |
| RDS storage autoscaling | You provision for today, storage grows up to a maximum you set | Storage only grows; it does not shrink |

A database that must be off for longer than seven days needs a schedule that stops it again, or a final snapshot and deletion with a restore later.

## Do less work in the database

| Problem | Cheaper fix than a larger instance |
|---|---|
| The same read queries repeat all day | Cache results in Amazon ElastiCache (or DynamoDB Accelerator for DynamoDB). One cache node can replace several replicas |
| Reporting queries slow down the primary | A read replica takes the reads. It is another instance on the bill, but cheaper than scaling the primary for everyone |
| Old rows are kept "just in case" | Export a snapshot to Amazon S3. The export is written in Apache Parquet and can be queried with Amazon Athena or Amazon Redshift Spectrum |
| Device metrics in a relational table | A purpose-built store such as Amazon Timestream, which moves ageing data from memory to cheaper storage by policy |
| Athena queries scan too much | Athena bills for data scanned. Columnar formats (Parquet, ORC), compression and partitioning cut the scan |

Read replica or cache? A replica answers any query, including new ones, with slightly stale data. A cache answers only what was asked before, but far cheaper per read. If the scenario says "the same items are requested repeatedly", the answer is the cache.

**Backups.** Automated RDS backups are kept between 0 and 35 days. Backup storage is billed by size, so a long retention period on a database that changes a lot costs money. Manual snapshots stay until you delete them, even after the DB instance is gone. Automated backups are removed with the instance, unless you choose to keep them. Review old manual snapshots, and move long-term archives to S3 by exporting them.

## Engine, licence and warehouse

Oracle and Microsoft SQL Server on Amazon RDS include a licence charge (or you bring your own licence for Oracle). MySQL, MariaDB, PostgreSQL and Amazon Aurora have none. When the scenario says "reduce licensing cost", the answer is a migration to an open-source engine or Aurora:

- **AWS Schema Conversion Tool (AWS SCT)** or DMS Schema Conversion converts the schema and code to the new engine.
- **AWS Database Migration Service (AWS DMS)** moves the data and keeps it in sync until you switch over to the new database.

A migration between the same engine (MySQL to Aurora MySQL) needs DMS only.

**Amazon Redshift**

| Option | Cost effect |
|---|---|
| RA3 nodes | Compute and managed storage are billed separately, so growing data does not force more nodes |
| Pause and resume | On-demand compute billing stops while the cluster is paused; storage is still billed |
| Redshift Serverless | Billed for capacity used while queries run; fits irregular analytics |
| Redshift Spectrum | Queries data in S3 without loading it; keep cold history in S3 instead of on the cluster |
| Reserved nodes | Commitment discount for a cluster that runs all the time |

## Exam traps

- **On-demand DynamoDB for steady high traffic.** It is the simplest mode, not the cheapest. Predictable load costs less with provisioned capacity, auto scaling and reserved capacity.
- **Stopping an RDS instance for a month.** It starts by itself after seven days and bills again.
- **Thinking a stopped database is free.** Storage and backups are still charged.
- **A read replica to cut cost.** A replica adds an instance. It solves read scaling. A cache is usually the cheaper answer for repeated reads.
- **Multi-AZ to scale reads.** A Multi-AZ DB instance standby serves no traffic and doubles the instance cost. It is for availability.
- **DMS alone for Oracle to PostgreSQL.** DMS moves data. The schema and stored code need SCT or DMS Schema Conversion.
- **Reserved DB instances for a database with unknown or irregular load.** The commitment is paid for every hour. Use Aurora Serverless v2 or stop the instance instead.
- **Deleting items with a scheduled scan to save storage.** The scan and deletes consume capacity. TTL deletes for free.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "unpredictable", "new application, traffic unknown" on DynamoDB | On-demand mode |
| "predictable traffic", "steady baseline" on DynamoDB | Provisioned with auto scaling, reserved capacity |
| "items are not needed after 30 days" | DynamoDB TTL |
| "used a few hours a day", "idle for long periods" relational | Aurora Serverless v2 |
| "development database, business hours only" | Stop on a schedule (seven-day limit) |
| "runs 24/7 for three years" | Reserved DB instances |
| "reduce licensing cost" | Open-source engine or Aurora, with SCT and DMS |
| "frequently run identical queries" | ElastiCache |
| "storage needs are hard to predict" | RDS storage autoscaling |
| "warehouse used only at month end" | Pause and resume, or Redshift Serverless |

## Read more

- [DynamoDB throughput capacity](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/capacity-mode.html)
- [DynamoDB table classes](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/HowItWorks.TableClasses.html)
- [Stopping an Amazon RDS DB instance temporarily](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_StopInstance.html)
- [Reserved DB instances for Amazon RDS](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_WorkingWithReservedDBInstances.html)
- [Exporting DB snapshot data to Amazon S3](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_ExportSnapshot.html)
- [Pausing and resuming a cluster in Amazon Redshift](https://docs.aws.amazon.com/redshift/latest/mgmt/rs-mgmt-pause-resume-cluster.html)
