---
id: sec-data
title: Data access, retention, backup and compliance
domain: secure
competency: sec-data
order: 6
minutes: 14
---

## The idea

Protecting data means three separate questions, which the exam mixes on purpose:

1. **Who can read it?** Access controls, mostly on Amazon S3.
2. **Can anyone delete or change it before its time?** Retention locks, also called WORM (write once, read many).
3. **Can we get it back?** Versions, replicas, backups and snapshots.

A control that answers one question does not answer the others. Replication does not stop a deletion, and a backup is not a retention lock. Encryption is in the previous lesson and storage class prices are in the cost lessons.

## Controlling access to S3 data

| Tool | What it is for |
|---|---|
| S3 Block Public Access | Four settings at account, bucket or access point level that **override** any policy or ACL that would make data public. On by default for new buckets. The guardrail against mistakes |
| Bucket policy | Resource policy on the bucket: cross-account access, require TLS (`aws:SecureTransport`), allow only a VPC endpoint or an organization |
| S3 Access Points | Named entry points to one bucket, each with its **own policy**, optionally limited to a VPC. For a shared bucket with many consumers |
| Presigned URL | **Temporary** access to one object for someone without AWS credentials. It carries the signer's permissions and expires: at most 7 days with IAM user credentials, and never later than the temporary credentials that signed it |
| CloudFront origin access control (OAC) | The bucket stays private and its policy allows only the CloudFront service principal for your distribution. Replaces the legacy origin access identity (OAI) |

With OAC, users cannot bypass Amazon CloudFront with the S3 URL. To decide *which* viewers may fetch content from CloudFront, add CloudFront signed URLs or signed cookies.

**Static website hosting** makes a bucket answer like a web server, with an index document and redirects. Its website endpoint has two limits that decide questions: it serves **HTTP only**, and the objects must be publicly readable. OAC does not work with the website endpoint. A static site that needs HTTPS or a private bucket is therefore served by CloudFront with OAC, from the bucket's regular endpoint and not the website endpoint.

## Stopping deletion and change

| Feature | What it does | Who can undo it |
|---|---|---|
| S3 Versioning | Keeps every version. A delete only adds a delete marker; the old versions remain | Anyone with permission to delete versions. Versioning can be suspended, never turned off |
| MFA delete | Requires an MFA code to permanently delete a version or to change the versioning state | Only the bucket owner's root user can enable it |
| S3 Object Lock, **governance** mode | A version cannot be deleted or overwritten until the retain-until date | Users with the `s3:BypassGovernanceRetention` permission |
| S3 Object Lock, **compliance** mode | The same, and the retention period cannot be shortened or the mode changed | **Nobody**, not even the root user |
| Object Lock **legal hold** | Protects a version with **no end date**, independent of any retention period | Users with `s3:PutObjectLegalHold` remove it when the case is over |
| S3 Glacier Vault Lock | A vault lock policy (for example "deny deletes for 7 years") on an S3 Glacier vault. After you start the lock you have 24 hours to test and complete it | Nobody once completed |

Object Lock needs S3 Versioning and works per object version. A bucket can have a default retention mode and period for new objects.

"Cannot be deleted by anyone for seven years" is compliance mode. "A few administrators must be able to override" is governance mode. "Keep until the investigation ends, date unknown" is a legal hold.

## Copies in other places

**S3 Replication** copies new objects asynchronously to another bucket: Same-Region Replication (SRR) or Cross-Region Replication (CRR). The destination can be in another account.

- Both buckets need versioning.
- Objects that existed before the rule are not copied. Use S3 Batch Replication for them.
- Delete markers are not replicated unless you enable delete marker replication. Deletions of a specific version are never replicated, so a malicious permanent delete in the source does not remove the replica.
- SRR fits a data residency rule (second copy, same Region). CRR fits disaster recovery and rules that demand distance.

**AWS Backup** is the central service for backups across Amazon EBS, Amazon EC2, Amazon RDS, Amazon Aurora, Amazon DynamoDB, Amazon EFS, Amazon FSx, S3 and others.

| Piece | Role |
|---|---|
| Backup plan | Rules: schedule, retention, move to cold storage, copy to another Region or account. Resources are assigned by tag or by ID |
| Backup vault | Container for recovery points, with its own KMS key and access policy |
| AWS Backup Vault Lock | WORM for a vault. Governance mode can be removed by privileged users. Compliance mode becomes immutable after a grace time of at least 3 days |
| Cross-Region copy | Protection against a Regional event |
| Cross-account copy | Protection against a compromised account. The accounts must be in the same organization in AWS Organizations |

Service-level backups:

| | Amazon RDS automated backups | Amazon RDS manual snapshots | Amazon EBS snapshots |
|---|---|---|---|
| Created by | RDS, daily plus transaction logs | You (or AWS Backup) | You, Amazon Data Lifecycle Manager or AWS Backup |
| Retention | 0 to 35 days; 0 turns them off | Until you delete them | Until deleted |
| Restore | Point in time within the retention period, always to a **new** DB instance | To a new DB instance | To a new volume |
| Sharing | Copy to a manual snapshot first | Other accounts, unless encrypted with the default AWS managed key | Other accounts; copy to other Regions |

EBS snapshots are incremental. **Amazon Data Lifecycle Manager** automates creating, retaining and deleting EBS snapshots and EBS-backed AMIs, selected by tag. Choose AWS Backup instead when one policy must cover several services or needs a locked vault.

## Classification, evidence and residency

| Need | Service or feature |
|---|---|
| Find which buckets hold personal or financial data | **Amazon Macie**: managed and custom data identifiers, S3 only |
| Download AWS's own SOC, PCI DSS or ISO reports; accept agreements such as a BAA | **AWS Artifact** |
| Prove that audit logs were not changed | **AWS CloudTrail log file integrity validation**: hourly signed digest files of log file hashes |
| Keep audit logs away from workload administrators | Organization trail into a bucket in a separate log archive account, with Object Lock or MFA delete |
| Keep data inside one country | Choose the Region; AWS does not move your data out of it. Enforce with a service control policy that denies other Regions (`aws:RequestedRegion`) and do not configure cross-Region copies |

## Exam traps

- **Replication as the answer to "prevent deletion".** Replication makes a copy. It does not lock anything.
- **Versioning alone for a compliance retention rule.** A user with `s3:DeleteObjectVersion` can still remove versions. Compliance needs Object Lock.
- **Governance mode when "no user, including the root user" may delete.** Governance can be bypassed with a permission. That wording means compliance mode.
- **A public bucket so that CloudFront can read it.** Keep Block Public Access on and use OAC.
- **The S3 website endpoint for a site that needs HTTPS.** It is HTTP only and needs public objects. Put CloudFront in front.
- **Restoring an RDS backup "into the existing instance".** Every restore creates a new DB instance with a new endpoint.
- **AWS Artifact to audit your own resources.** Artifact holds AWS's reports. Your own compliance is AWS Config and AWS Audit Manager.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "no bucket in the account may ever be public" | Block Public Access at account level |
| "temporary download link", "upload without AWS credentials" | Presigned URL |
| "static website with HTTPS", "bucket must stay private" | CloudFront with OAC, not the S3 website endpoint |
| "WORM", "cannot be deleted by anyone" | Object Lock compliance mode |
| "legal investigation, unknown duration" | Legal hold |
| "central backup policy across services and accounts" | AWS Backup |
| "backups must be immutable" | AWS Backup Vault Lock |
| "compliance reports from AWS" | AWS Artifact |
| "detect tampering with CloudTrail logs" | Log file integrity validation |

## Read more

- [Blocking public access to your Amazon S3 storage](https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html)
- [Locking objects with Object Lock](https://docs.aws.amazon.com/AmazonS3/latest/userguide/object-lock.html)
- [What does Amazon S3 replicate?](https://docs.aws.amazon.com/AmazonS3/latest/userguide/replication-what-is-isnot-replicated.html)
- [AWS Backup Vault Lock](https://docs.aws.amazon.com/aws-backup/latest/devguide/vault-lock.html)
- [Introduction to backups in Amazon RDS](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_WorkingWithAutomatedBackups.html)
- [Validating CloudTrail log file integrity](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-log-file-validation-intro.html)
