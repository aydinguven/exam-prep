---
id: perf-data
title: "Data ingestion and analytics: Kinesis, Glue, Athena, EMR and data transfer"
domain: performing
competency: perf-data
order: 5
minutes: 16
---

## The idea

A data pipeline has four stages:

1. **Ingest**: stream or batch.
2. **Store**: almost always Amazon S3, as the data lake.
3. **Transform**: clean the data, convert it to a columnar format, and catalog it.
4. **Query or visualize**.

A scenario names the stage and adds a constraint: how fresh the data must be, how much operational work is acceptable, which tools the team already uses. Getting bulk data into AWS is a separate decision made by arithmetic: data size divided by bandwidth.

## Streaming ingestion

| Service | What it is | Pick it when | It is not |
|---|---|---|---|
| Amazon Kinesis Data Streams | A durable stream that your own consumers read | Several applications consume the same records, records must be replayed, real-time processing | A delivery service: you provide the consumers |
| Amazon Data Firehose (formerly Kinesis Data Firehose) | Fully managed delivery to a destination | Load streaming data into S3, Amazon Redshift, Amazon OpenSearch Service, Splunk, Apache Iceberg tables or an HTTP endpoint with no code | Real time or replayable: it buffers by size or time, so delivery is near real time |
| Amazon Managed Service for Apache Flink (formerly Kinesis Data Analytics) | Managed Apache Flink applications in Java, Scala, Python or SQL | Computations on the stream itself: time windows, aggregations | A store or a delivery tool |
| Amazon Managed Streaming for Apache Kafka (Amazon MSK) | Managed Apache Kafka | The company already uses Kafka and wants no application changes | The least-effort choice when nothing depends on Kafka |
| Amazon Kinesis Video Streams | Ingestion of live video from cameras and other devices | Video must be stored, played back or analysed, for example with Amazon Rekognition | For other kinds of streaming data |

Kinesis Data Streams details:

- Records are kept 24 hours by default and up to 365 days, so consumers can reprocess them.
- Provisioned mode: each shard takes up to 1 MB or 1,000 records per second in and 2 MB per second out. More throughput means more shards. On-demand mode scales without capacity planning.
- Records with the same partition key go to the same shard and stay in order.

Firehose can convert JSON records to Apache Parquet or ORC before writing to S3 and can call an AWS Lambda function to transform records. It can read from a Kinesis data stream.

## Transform and catalog

**AWS Glue** is serverless data integration.

- A **crawler** scans a data store such as an S3 prefix, infers the schema and writes table definitions to the **Glue Data Catalog**.
- The Data Catalog is the central metastore. Amazon Athena, Amazon Redshift Spectrum and Amazon EMR all read table definitions from it.
- **ETL jobs** run on a serverless Apache Spark engine. The classic exam task is converting CSV or JSON to Parquet and partitioning it. Job bookmarks let a scheduled job process only new data.

**Amazon EMR** runs Apache Spark, Hadoop, Hive and similar frameworks on clusters that you size (also on Amazon EKS or as EMR Serverless). Choose it to migrate existing Hadoop or Spark jobs or to control the framework and cluster. For a plain transform with "least operational overhead", Glue is the better choice.

AWS Data Pipeline is the older service for scheduled data movement and transformation. It is in maintenance mode and closed to new customers. AWS Glue and AWS Step Functions do that work now, but the name is still on the exam guide.

Why Parquet: it is columnar and compressed. A query reads only the columns it needs, so it scans less data and runs faster.

## Query, search and visualize

| Service | Use it for | Deciding words |
|---|---|---|
| Amazon Athena | Serverless SQL directly on files in S3; you pay for the queries you run | "ad hoc", "no infrastructure", "data stays in S3" |
| Amazon Redshift | Data warehouse for complex joins and aggregations over large structured datasets, for many BI users | "data warehouse", "complex analytical queries run all day" |
| Redshift Spectrum | Query S3 data from Redshift without loading it, joined with warehouse tables | "extend the existing Redshift cluster to data in S3" |
| Amazon OpenSearch Service | Full-text search, log analytics and dashboards, near real time | "search", "application logs", "Elasticsearch" |
| Amazon QuickSight | Business intelligence dashboards for business users | "dashboards", "visualize", "share with managers" |

Athena performance comes from the data layout: partition the data (for example by date) and store it in Parquet or ORC.

On the name: the exam guide now lists **Amazon Quick**, and the documentation calls the service AWS Quick. QuickSight continues inside it as the Quick Sight feature for dashboards and BI. Older questions say Amazon QuickSight.

## The data lake and AWS Lake Formation

A data lake keeps raw and processed data in S3, described by the Glue Data Catalog. IAM and bucket policies control access only per bucket or prefix.

**AWS Lake Formation** adds a central permissions model on top of the Data Catalog: grant and revoke on databases, tables, columns, rows and cells, and tag-based access control. Athena, Redshift Spectrum, EMR, Glue and Quick enforce these permissions. "Analysts must see only some columns of a table" points to Lake Formation, not to bucket policies.

## Moving data into AWS

| Service | Use it for |
|---|---|
| AWS DataSync | Online copy from NFS, SMB, HDFS or object storage to S3, Amazon EFS or Amazon FSx, and between AWS storage services. An agent runs on premises. It schedules tasks, encrypts in transit and verifies integrity. |
| AWS Transfer Family | Managed SFTP, FTPS, FTP and AS2 endpoints that store files in S3 or EFS. Partners keep their existing file transfer clients. |
| AWS Storage Gateway | Ongoing hybrid access from on-premises applications through NFS, SMB, iSCSI or virtual tape. Not a migration tool. |
| AWS Direct Connect | A dedicated private link with consistent throughput for recurring transfers. Provisioning takes time, so it does not solve an urgent one-time copy. |
| AWS Snow Family | Offline transfer on a shipped device when the network is too slow or absent. |
| Amazon AppFlow | Data from SaaS applications such as Salesforce into S3 or Redshift, on a schedule or on an event, with no code. |
| AWS Data Exchange | Subscribing to data sets that other companies publish, delivered into your account. |

Snow Family today: Snowcone and Snowmobile are retired. Snowball Edge remains (Storage Optimized with 210 TB, and Compute Optimized), but new customers can no longer order it. AWS points them to DataSync for online transfer and to AWS Data Transfer Terminal for physical transfer. The exam guide still lists the Snow Family.

The arithmetic: 100 TB over a dedicated 100 Mbps link takes about 93 days, and over 1 Gbps about 9 days, at full utilization. If the stated window is shorter than the network allows, the answer is an offline device. If the network is fast enough, DataSync is less work.

Batch or streaming: files that arrive nightly are a batch job (Glue on a schedule). Events that must be acted on within seconds are a stream. "Near real time, load into S3" is Firehose.

## Exam traps

- **Firehose when several consumers must replay data.** Firehose only delivers. Replay and multiple consumers need Kinesis Data Streams.
- **Kinesis Data Streams with custom consumers when the goal is just "store it in S3".** Firehose does it with no code.
- **Redshift for occasional ad hoc queries on S3 files.** Athena needs no cluster and no loading.
- **EMR for a simple CSV to Parquet conversion with least overhead.** Glue is serverless.
- **Bucket policies for column-level access.** S3 cannot see columns. Use Lake Formation.
- **Storage Gateway or Transfer Family for a one-time bulk migration of a file server.** That is DataSync.
- **Direct Connect for a transfer due next week.** It cannot be provisioned in time.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "clickstream delivered to S3 with the least operational overhead" | Amazon Data Firehose |
| "multiple applications process the same stream", "replay" | Kinesis Data Streams |
| "sliding window aggregation on streaming data" | Managed Service for Apache Flink |
| "existing Apache Kafka applications" | Amazon MSK |
| "analysts run SQL on S3, pay per query" | Amazon Athena |
| "partners upload files over SFTP" | AWS Transfer Family |
| "migrate an NFS share, verify integrity, over the network" | AWS DataSync |
| "petabytes, limited bandwidth, weeks not months" | Snow Family device |
| "ingest video from thousands of cameras" | Amazon Kinesis Video Streams |
| "subscribe to third-party data sets" | AWS Data Exchange |

## Read more

- [Kinesis Data Streams quotas and limits](https://docs.aws.amazon.com/streams/latest/dev/service-sizes-and-limits.html)
- [What is Amazon Data Firehose?](https://docs.aws.amazon.com/firehose/latest/dev/what-is-this-service.html)
- [What is AWS Glue?](https://docs.aws.amazon.com/glue/latest/dg/what-is-glue.html)
- [Optimize Athena performance](https://docs.aws.amazon.com/athena/latest/ug/performance-tuning.html)
- [What is AWS Lake Formation?](https://docs.aws.amazon.com/lake-formation/latest/dg/what-is-lake-formation.html)
- [What is AWS DataSync?](https://docs.aws.amazon.com/datasync/latest/userguide/what-is-datasync.html)
