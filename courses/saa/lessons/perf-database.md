---
id: perf-database
title: "Databases: RDS, Aurora, DynamoDB, caching and read replicas"
domain: performing
competency: perf-database
order: 3
minutes: 15
---

## The idea

You make two decisions. First, the data model. Joins and transactions need a relational engine. Key lookups at any scale, documents, graphs and in-memory reads each have a purpose-built service. Second, the kind of load. Replicas and caches help with many reads. Many writes need a bigger writer, faster storage, or a database that spreads writes over partitions. Most wrong options fix the wrong kind of load.

## Choosing the database

| Need | Service | Notes |
|---|---|---|
| Relational, a specific engine, least change | Amazon Relational Database Service (Amazon RDS) | Db2, MariaDB, MySQL, PostgreSQL, Oracle, SQL Server |
| Relational, MySQL or PostgreSQL compatible, higher performance and availability | Amazon Aurora | Shared storage volume, up to 15 replicas |
| Key-value at any scale, single-digit millisecond, serverless | Amazon DynamoDB | Design starts from the access patterns |
| MongoDB-compatible documents | Amazon DocumentDB | JSON documents |
| Cache or session store, microsecond reads | Amazon ElastiCache | Valkey, Redis OSS or Memcached |
| In-memory and durable, used as the primary database | Amazon MemoryDB | Valkey and Redis OSS compatible, Multi-AZ transaction log |
| Highly connected data: social graph, fraud rings, recommendations | Amazon Neptune | Graph database |
| Apache Cassandra workloads | Amazon Keyspaces | Serverless |
| Time series: metrics, IoT readings | Amazon Timestream | LiveAnalytics is closed to new customers; Timestream for InfluxDB remains |
| Analytics over huge tables (OLAP) | Amazon Redshift | Columnar data warehouse, not for transactions |

Amazon QLDB, the ledger database, has been discontinued. MemoryDB and Timestream are not on the exam guide's in-scope list, so one line each is enough.

Engine choice: keep the engine when the application depends on its features. Move to MySQL or PostgreSQL (RDS or Aurora) to drop commercial licenses.

## RDS and Aurora performance

**RDS storage** is General Purpose SSD (`gp3`, `gp2`) or Provisioned IOPS SSD (`io2` Block Express, `io1`). When the scenario states a required number of IOPS or an I/O-intensive transactional workload, choose Provisioned IOPS.

**Read replicas** copy changes asynchronously from the primary, so reads can be slightly stale.

| | RDS read replica | Multi-AZ standby (DB instance deployment) | Aurora Replica |
|---|---|---|---|
| Purpose | Scale reads, reporting, cross-Region copy | Availability | Both |
| Replication | Asynchronous | Synchronous | Shared storage; lag is usually well under 100 ms |
| Serves reads | Yes, on its own endpoint | No | Yes, through the reader endpoint |
| Count | Default quota of 15 per primary | 1 | Up to 15 |
| Failover target | Manual promotion | Automatic | Automatic |

The application must send read queries to the replica endpoint. Replicas do not help a write-heavy workload.

**Aurora** separates compute from a cluster volume that keeps copies of the data across three Availability Zones and grows on its own. The writer and all replicas use the same volume, so replica lag is small. The cluster endpoint points to the writer. The reader endpoint spreads connections over the replicas.

- **Aurora Serverless v2** scales capacity in Aurora capacity units (ACUs) within a minimum and maximum that you set. It suits variable load.
- **Aurora Global Database** has one primary Region for writes and read-only secondary Regions, with replication lag typically under a second. Use it for local reads worldwide and cross-Region disaster recovery.

**Amazon RDS Proxy** pools and shares database connections. Use it when many short-lived clients, typically Lambda functions, exhaust the connection limit, and to keep application connections during a failover. It can enforce IAM authentication and read credentials from AWS Secrets Manager. It does not cache query results.

## DynamoDB

- **Partition key.** DynamoDB spreads items by the hash of the partition key. Choose an attribute with many distinct values and even access, such as a user ID. A low-cardinality key such as a status or a date creates a hot partition and throttling. An optional sort key orders items inside a partition and enables range queries. The maximum item size is 400 KB.
- **Capacity modes.** On-demand: pay per request, no planning, for new, spiky or unpredictable workloads. Provisioned: you set read and write capacity units, usually with auto scaling, for steady and predictable traffic at lower cost.
- **Capacity units.** One read capacity unit (RCU) is one strongly consistent read per second, or two eventually consistent reads, of an item up to 4 KB. One write capacity unit (WCU) is one write per second of an item up to 1 KB. Larger items use more units, rounded up: a strongly consistent read of a 9 KB item takes 3 RCUs, and a write of a 2.5 KB item takes 3 WCUs. So eventually consistent reads cost half, and small items cost less.

| | Global secondary index (GSI) | Local secondary index (LSI) |
|---|---|---|
| Keys | Any partition key and optional sort key | Same partition key as the table, different sort key |
| Created | At any time | Only when the table is created |
| Throughput | Its own | Shares the table's |
| Read consistency | Eventual only | Eventual or strong |
| Quota per table | 20 by default | 5 |

- **DynamoDB Accelerator (DAX)** is an in-memory cache in front of a table with the same API, so the application needs almost no code change. It brings eventually consistent reads from milliseconds to microseconds. It does not serve strongly consistent reads from the cache and does not help write-heavy tables.
- **DynamoDB Streams** records item changes in order and keeps them for 24 hours.
- **Time to Live (TTL)** deletes items after a timestamp attribute passes, within a few days, without consuming write capacity. 

## Caching with ElastiCache

| | Valkey or Redis OSS | Memcached |
|---|---|---|
| Data types | Strings, hashes, lists, sets, sorted sets, geospatial | Simple key and value |
| Replication and automatic failover | Yes, Multi-AZ | No |
| Pub/sub | Yes | No |
| Multi-threaded | No | Yes |
| Pick it for | Leaderboards, sessions that must survive a node failure, most caches | The simplest cache on large multi-core nodes |

| Strategy | How it works | Cost |
|---|---|---|
| Lazy loading | Read the cache; on a miss read the database and store the result | Only requested data is cached. A miss is slower, and data can be stale. |
| Write-through | Every database write also updates the cache | Data is fresh. Every write pays extra, and unread data fills the cache. |

Combine both, with a TTL on each key so that cached data never gets too old.

## Migrating databases

| Migration | Tools |
|---|---|
| Homogeneous (same engine, for example Oracle to RDS for Oracle) | AWS Database Migration Service (AWS DMS), or native tools |
| Heterogeneous (different engines, for example Oracle to Aurora PostgreSQL) | AWS Schema Conversion Tool (AWS SCT) converts the schema and code, then AWS DMS moves the data |

DMS keeps the source in use and can copy ongoing changes until you switch over, so the downtime is minimal.

## Exam traps

- **Multi-AZ to improve read performance.** The standby of a Multi-AZ DB instance serves no traffic. Use read replicas.
- **Read replicas for a write bottleneck.** Every replica must apply the same writes.
- **ElastiCache in front of DynamoDB with "minimal code changes".** DAX keeps the DynamoDB API. ElastiCache needs caching logic in the application.
- **DAX for strongly consistent reads.** DAX serves eventually consistent reads.
- **Adding an LSI to an existing table.** LSIs exist only from table creation. Add a GSI.
- **A bigger DB instance for "too many connections" from Lambda.** RDS Proxy pools connections.
- **DMS alone for Oracle to PostgreSQL.** Convert the schema first.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "reporting queries slow down the production database" | Read replica, with reports pointed at it |
| "unpredictable traffic, no capacity planning" on DynamoDB | On-demand mode |
| "Lambda functions exhaust database connections" | RDS Proxy |
| "query the table by a different attribute" | Global secondary index |
| "how much capacity for N reads per second of items of X KB" | RCU and WCU arithmetic: 4 KB per read unit, 1 KB per write unit, half for eventually consistent reads |
| "leaderboard", "sorted", "cache must survive node failure" | ElastiCache for Valkey or Redis OSS |
| "migrate with minimal downtime, source stays online" | AWS DMS with ongoing replication |

## Read more

- [Working with DB instance read replicas](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_ReadRepl.html)
- [Amazon RDS DB instance storage](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/CHAP_Storage.html)
- [Amazon RDS Proxy](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/rds-proxy.html)
- [Improving data access with secondary indexes](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/SecondaryIndexes.html)
- [In-memory acceleration with DynamoDB Accelerator (DAX)](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/DAX.html)
- [Caching strategies](https://docs.aws.amazon.com/AmazonElastiCache/latest/dg/Strategies.html)
