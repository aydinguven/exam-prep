---
id: cost-storage
title: Storage cost
domain: cost
competency: cost-storage
order: 1
minutes: 14
---

## The idea

Storage cost has three parts: what you pay to **keep** a gigabyte, what you pay to **read** it back, and how long you are **committed** to it. Cheap storage classes lower the first part and raise the other two. So read the access pattern in the scenario. How often is the data read? How fast must it come back? How long is it kept? How large are the objects?

## Amazon S3 storage classes

| Storage class | Minimum duration | Read access | When to choose it, or not |
|---|---|---|---|
| S3 Standard | None | Milliseconds | Frequent access, no retrieval fee |
| S3 Intelligent-Tiering | None | Milliseconds (optional archive tiers are asynchronous) | Unknown or changing access. Monitoring charge per object, no retrieval fee |
| S3 Standard-IA | 30 days | Milliseconds | Rarely read, multi-AZ. Per-GB retrieval fee |
| S3 One Zone-IA | 30 days | Milliseconds | One Availability Zone: only for data you can re-create |
| S3 Glacier Instant Retrieval | 90 days | Milliseconds | Read about once a quarter, needed immediately |
| S3 Glacier Flexible Retrieval | 90 days | Expedited 1 to 5 minutes, Standard 3 to 5 hours, Bulk 5 to 12 hours | Archive; Bulk retrievals are free |
| S3 Glacier Deep Archive | 180 days | Standard within 12 hours, Bulk within 48 hours | Lowest storage price, kept for years |
| S3 Express One Zone | None | Single-digit milliseconds | One Availability Zone. Chosen for latency, not cheap storage |

Details that decide questions:

- **Minimum duration.** Delete or transition an object early and you still pay for the rest of the period.
- **Minimum billable object size.** Standard-IA, One Zone-IA and Glacier Instant Retrieval bill every object as at least 128 KB. Tiny objects can cost more there than in S3 Standard.
- **Archive overhead.** Glacier Flexible Retrieval and Deep Archive add 40 KB of metadata per object. Combine small files into larger archives first.
- **Intelligent-Tiering** moves an object to the Infrequent Access tier after 30 days without access, and to the Archive Instant Access tier after 90 days. When the object is read, it moves back. Objects under 128 KB are not monitored. The deeper archive tiers are opt-in.
- **Restore first.** Objects in Glacier Flexible Retrieval or Deep Archive must be restored before a read. Deep Archive has no Expedited option.

## Lifecycle rules and visibility

An S3 Lifecycle configuration applies **transition** and **expiration** actions to a bucket, a prefix or a set of tags. Transitions only go down the list. By default, lifecycle does not transition objects smaller than 128 KB.

```json
{
  "Rules": [{
    "Status": "Enabled",
    "Filter": { "Prefix": "logs/" },
    "Transitions": [{ "Days": 90, "StorageClass": "GLACIER" }],
    "Expiration": { "Days": 365 },
    "NoncurrentVersionExpiration": { "NoncurrentDays": 30 },
    "AbortIncompleteMultipartUpload": { "DaysAfterInitiation": 7 }
  }]
}
```

Two hidden costs have their own actions. In a versioned bucket every overwrite and delete keeps the old version, and you pay for it until a `NoncurrentVersionExpiration` (or transition) rule removes it. Parts of multipart uploads that never completed are billed until `AbortIncompleteMultipartUpload` removes them.

| Tool | What it tells you |
|---|---|
| S3 Storage Lens | Usage and activity metrics across the accounts, Regions and buckets of an organization, with cost recommendations |
| Storage class analysis | Watches access patterns in one bucket and recommends when to move objects from Standard to Standard-IA, nothing else |
| Requester Pays | The requester pays for requests and downloads; the owner still pays for storage. Anonymous access stops working |

Uploads cost per request, so many small files are cheaper to send as one batch archive than as individual PUT requests.

## Block and file storage

Amazon Elastic Block Store (Amazon EBS) bills for **provisioned** size, used or not, also while the instance is stopped or the volume is detached.

| Volume type | Use it when | Cost note |
|---|---|---|
| gp3 | Default SSD | 3,000 IOPS and 125 MiB/s included at any size; more is bought separately. Lower price per GiB than gp2 |
| gp2 | Older default | IOPS grow only with size, so volumes get oversized. Migrate to gp3 |
| st1 (Throughput Optimized HDD) | Large sequential reads: logs, ETL | Cheap per GiB, cannot be a boot volume |
| sc1 (Cold HDD) | Rarely read sequential data | Lowest EBS price, cannot be a boot volume |

EBS snapshots are **incremental**: each one stores only the blocks changed since the previous snapshot. The **EBS Snapshots Archive** tier is cheaper for snapshots kept 90 days or longer. An archived snapshot is a full snapshot, has a 90-day minimum and can take up to 72 hours to restore. Delete unattached volumes after a final snapshot.

Amazon Elastic File System (Amazon EFS) bills for what you store. Lifecycle management moves files that nobody reads to cheaper classes: to **EFS Infrequent Access** after 30 days and to **EFS Archive** after 90 days (both are defaults you can change). The colder classes charge for reads. A One Zone file system costs less than a Regional one.

For Amazon FSx, these choices lower the cost:

- Single-AZ instead of Multi-AZ for data that is not critical.
- HDD storage and data deduplication on FSx for Windows File Server.
- Scratch file systems on FSx for Lustre for temporary processing.
- The capacity pool tier on FSx for NetApp ONTAP for cold data.

## Moving data in and keeping backups

Data transfer into AWS is free, so the cost is time, bandwidth and the service used.

| Option | Fits | Does not fit |
|---|---|---|
| AWS DataSync | Online copy or scheduled sync from NFS or SMB to S3, EFS or FSx | Data too large for the link in the time allowed |
| AWS Snowball Edge (Snow Family) | Offline transfer when the network would take weeks | Ongoing synchronisation |
| AWS Transfer Family | Partners that keep using SFTP, FTPS or FTP, with files landing in S3 or EFS | Bulk migration |
| AWS Storage Gateway | Ongoing hybrid access: on-premises applications keep file, volume or tape interfaces | A one-time migration |
| AWS Direct Connect | Steady, large, long-term transfer | A one-off job: slow to provision, fixed port charge |

Estimate first: a 100 Mbps link moves about 1 TB a day if it does nothing else, so 50 TB takes close to two months. A Snowball Edge device is the cheaper and faster answer. (AWS no longer offers Snowball Edge to new customers, but the exam guide still lists the Snow Family, so expect it as an answer.)

AWS Backup plans set a **retention period** and can move recovery points to **cold storage**. A backup must stay in cold storage at least 90 days, so retention has to be at least 90 days longer than the transition. Only some resource types support cold storage, among them Amazon EFS and Amazon EBS.

## Exam traps

- **One Zone-IA for the only copy of important data.** The data is lost if the Availability Zone is destroyed. It fits data that can be re-created.
- **Standard-IA for data deleted after two weeks.** The 30-day minimum is billed anyway.
- **Glacier Deep Archive when the data must return in minutes.** Its fastest retrieval is within 12 hours. For milliseconds use Glacier Instant Retrieval; for minutes use Flexible Retrieval with Expedited.
- **Intelligent-Tiering for a known pattern.** If objects are never read after 30 days, a lifecycle rule costs less than paying for monitoring.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "unknown" or "unpredictable access patterns" | S3 Intelligent-Tiering |
| "rarely accessed, must be available immediately" | Standard-IA, or Glacier Instant Retrieval for long-lived archives |
| "can be re-created", "secondary copy" | S3 One Zone-IA |
| "retained 7 years, retrieval within 12 hours is acceptable" | S3 Glacier Deep Archive |
| "consumers should pay for downloads" | Requester Pays |
| "limited bandwidth, tens of terabytes, deadline in days" | Snowball Edge |

## Read more

- [Understanding and managing Amazon S3 storage classes](https://docs.aws.amazon.com/AmazonS3/latest/userguide/storage-class-intro.html)
- [Transitioning objects using Amazon S3 Lifecycle](https://docs.aws.amazon.com/AmazonS3/latest/userguide/lifecycle-transition-general-considerations.html)
- [Understanding archive retrieval options](https://docs.aws.amazon.com/AmazonS3/latest/userguide/restoring-objects-retrieval-options.html)
- [Amazon EBS volume types](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volume-types.html)
- [Archive Amazon EBS snapshots](https://docs.aws.amazon.com/ebs/latest/userguide/snapshot-archive.html)
- [Managing storage lifecycle in Amazon EFS](https://docs.aws.amazon.com/efs/latest/ug/lifecycle-management-efs.html)
