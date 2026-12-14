---
id: perf-storage
title: "Storage: S3, EBS, EFS, FSx and hybrid storage"
domain: performing
competency: perf-storage
order: 1
minutes: 14
---

## The idea

Every storage question starts with one decision: how does the application talk to the data?

- **Object** storage (Amazon Simple Storage Service, Amazon S3): whole objects over an HTTPS API. Practically unlimited capacity, no file locking, no in-place edits.
- **Block** storage (Amazon Elastic Block Store, Amazon EBS, and instance store): a raw disk for one instance. Lowest latency, used for boot volumes and databases.
- **File** storage (Amazon Elastic File System, Amazon EFS, and Amazon FSx): a shared file system that many clients mount at once, with directories, permissions and locks.

Then one or two details in the scenario pick the service:

- The protocol (NFS, SMB, iSCSI, Lustre).
- The operating system.
- How many instances share the data.
- The performance figure (IOPS, throughput, latency).

## S3 performance

S3 scales request rates per prefix: at least 3,500 PUT/COPY/POST/DELETE or 11,000 GET/HEAD requests per second per partitioned prefix (older material quotes 5,500 for GET/HEAD). Spreading keys over more prefixes multiplies the rate. A sudden jump can return `503 Slow Down` while S3 scales.

| Need | Feature | What to remember |
|---|---|---|
| Upload large objects fast and survive a dropped connection | Multipart upload | Consider it from about 100 MB. Parts are 5 MiB to 5 GiB, at most 10,000 parts, uploaded in parallel and retried one by one. |
| Download a large object fast, or read only part of it | Byte-range fetches | Parallel `Range` GETs; a failed range is retried alone. |
| Clients far from the bucket's Region upload over the internet | S3 Transfer Acceleration | Data enters at a CloudFront edge location and travels on the AWS network. Enabled per bucket; the bucket name must not contain periods. |
| Many users download the same objects | Amazon CloudFront | Caching at the edge. Transfer Acceleration does not cache. |

## EBS volume types and instance store

**IOPS** measures small random operations (databases). **Throughput** in MiB/s measures large sequential reads and writes (logs, analytics, streaming). SSD types are chosen for IOPS, HDD types for throughput.

| Type | Performance | Use it when |
|---|---|---|
| `gp3` | 3,000 IOPS and 125 MiB/s included at any size; IOPS and throughput are provisioned separately from size, up to 80,000 IOPS and 2,000 MiB/s (older material: 16,000 and 1,000) | Default choice: boot volumes, most databases, dev and test |
| `gp2` | 3 IOPS per GiB, minimum 100, maximum 16,000; small volumes burst to 3,000 | Legacy. More IOPS means a bigger volume. |
| `io2` Block Express | Up to 256,000 IOPS and 4,000 MiB/s, 99.999% durability, sub-millisecond latency | Critical databases that need sustained high IOPS |
| `io1` | Up to 64,000 IOPS | Previous generation |
| `st1` | Throughput-optimized HDD, up to 500 MiB/s | Big sequential workloads: log processing, data warehouse, Amazon EMR |
| `sc1` | Cold HDD, up to 250 MiB/s | Infrequently read sequential data at the lowest price |

Rules that decide questions:

- `st1` and `sc1` cannot be boot volumes and are poor at random I/O.
- A volume lives in one Availability Zone and attaches to instances in that zone.
- **Multi-Attach** lets one Provisioned IOPS volume (`io1`, `io2`) attach to up to 16 Nitro instances in the same Availability Zone. It is not a shared file system. The application, or a cluster-aware file system, must coordinate the writes.
- Elastic Volumes change size, type, IOPS and throughput without detaching.
- The documentation also lists Adaptive variants (`gp3a`, `io2a`): same performance limits, billed for used storage.

**Instance store** is a disk physically attached to the host. It gives very high IOPS at no extra cost, but the data survives only a reboot. It is lost when the instance stops, hibernates or terminates, or when the disk fails. Use it for caches, scratch space and data that is replicated elsewhere.

## Shared file systems: EFS and FSx

| Service | Protocol and clients | Pick it when the scenario says |
|---|---|---|
| Amazon EFS | NFSv4, Linux clients (not Windows) | Shared POSIX file system for many Linux instances, containers or Lambda functions across Availability Zones; grows and shrinks on its own |
| Amazon FSx for Windows File Server | SMB, Active Directory, NTFS ACLs | Windows file shares, SharePoint, SQL Server shares, home directories |
| Amazon FSx for Lustre | Lustre client on Linux | High performance computing (HPC), machine learning, video processing; sub-millisecond latency; linked to an S3 bucket as data repository |
| Amazon FSx for NetApp ONTAP | NFS, SMB and iSCSI at the same time; Linux, Windows, macOS | Existing NetApp workloads, multi-protocol access, snapshots, clones, replication |
| Amazon FSx for OpenZFS | NFS | Moving ZFS or other Linux file servers to AWS |

EFS details:

- A Regional file system stores data across multiple Availability Zones, with one mount target per zone. One Zone is cheaper and less resilient.
- Performance modes: **General Purpose** (lowest latency, recommended) and **Max I/O** (previous generation, higher latency per operation).
- Throughput modes: **Elastic** (recommended, for spiky or unpredictable load), **Provisioned** (you set a known throughput), **Bursting** (throughput grows with the data stored). A small file system that runs out of burst credits needs Elastic or Provisioned.

FSx for Lustre offers **scratch** file systems (no replication, short-lived processing) and **persistent** ones (replicated, longer workloads). FSx for Windows File Server offers Single-AZ and Multi-AZ deployments.

## Hybrid storage: AWS Storage Gateway

Storage Gateway runs as a virtual machine or hardware appliance on premises. Applications keep a standard protocol and a local cache while the data lands in AWS.

| Gateway | On-premises interface | Stored in AWS as |
|---|---|---|
| S3 File Gateway | NFS or SMB file share | Objects in S3, one object per file, usable by other AWS services |
| Volume Gateway, cached volumes | iSCSI block volumes | All data in S3, frequently used data cached locally |
| Volume Gateway, stored volumes | iSCSI block volumes | Full dataset stays on premises; point-in-time snapshots go to AWS as EBS snapshots |
| Tape Gateway | iSCSI virtual tape library for existing backup software | Virtual tapes in S3, archived to S3 Glacier Flexible Retrieval or S3 Glacier Deep Archive |

FSx File Gateway is closed to new customers. Storage Gateway is for ongoing hybrid access. For a one-time or scheduled copy, use AWS DataSync (see the data ingestion lesson).

## Exam traps

- **EFS for Windows instances.** EFS is NFS for Linux. Windows and SMB point to FSx for Windows File Server.
- **EBS Multi-Attach as shared storage across Availability Zones.** It works in one zone, only on `io1` and `io2`, and needs a cluster-aware application. "Shared across zones" is EFS or FSx.
- **Transfer Acceleration to speed up downloads for many viewers.** It accelerates long-distance transfers into and out of one bucket. Caching for viewers is CloudFront.
- **Instance store for a database that must survive a stop.** The data is gone after stop or terminate.
- **A bigger `gp3` volume to get more IOPS.** That is `gp2` behavior. On `gp3` you raise IOPS without growing the volume.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "shared by Linux instances in several Availability Zones", "POSIX" | Amazon EFS |
| "SMB", "Active Directory", "Windows file shares" | FSx for Windows File Server |
| "HPC", "process data that is in S3 with a parallel file system" | FSx for Lustre |
| "sustained 100,000 IOPS", "sub-millisecond" | `io2` Block Express |
| "users on other continents upload large files to one bucket" | S3 Transfer Acceleration with multipart upload |
| "on-premises servers need an NFS share backed by S3" | S3 File Gateway |
| "keep the existing tape backup software" | Tape Gateway |

## Read more

- [Optimizing Amazon S3 performance](https://docs.aws.amazon.com/AmazonS3/latest/userguide/optimizing-performance.html)
- [Amazon EBS volume types](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volume-types.html)
- [Attach a volume to multiple instances with Multi-Attach](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volumes-multi.html)
- [Amazon EFS performance specifications](https://docs.aws.amazon.com/efs/latest/ug/performance.html)
- [What is FSx for Lustre?](https://docs.aws.amazon.com/fsx/latest/LustreGuide/what-is.html)
- [What is Amazon S3 File Gateway?](https://docs.aws.amazon.com/filegateway/latest/files3/what-is-file-s3.html)
