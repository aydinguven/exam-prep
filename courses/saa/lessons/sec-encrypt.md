---
id: sec-encrypt
title: "Encryption at rest and in transit: KMS and ACM"
domain: secure
competency: sec-encrypt
order: 5
minutes: 20
---

## The idea

Encryption questions are about **who holds the key, who may use it, and how much work that is**. At rest, AWS services encrypt with a key from AWS Key Management Service (AWS KMS); the choice is which kind of key. In transit, the answer is TLS, and AWS Certificate Manager (ACM) issues and renews the certificate.

## KMS keys

| Key type | Who manages it | You can | Typical use |
|---|---|---|---|
| **AWS owned key** | AWS, outside your account | Nothing: not visible, no audit in your AWS CloudTrail | Default encryption where you have no requirements (SSE-S3, default Amazon DynamoDB encryption) |
| **AWS managed key** (alias `aws/service`) | AWS, in your account | View it and see its use in CloudTrail. You cannot edit its key policy, disable it or change rotation. Rotated every year | Encryption with an audit trail and no key management |
| **Customer managed key** | You | Write the key policy, create grants, enable or disable, rotate, schedule deletion, allow other accounts | "The company must control who can use the key", cross-account access, custom rotation |

Facts that decide questions:

- **Key policy.** Every KMS key has one, and it is the primary control. IAM policies work for a key only if the key policy allows it. Cross-account use needs the key policy to name the other account **and** an IAM policy in that account.
- **Grants** give a principal (often an AWS service) temporary, narrow use of a key without a key policy change.
- **Automatic rotation** is optional for symmetric customer managed keys, with a default period of 365 days. The key ID, ARN and policies stay the same, KMS keeps the old key material, and old data is still decrypted. Nothing is re-encrypted. Asymmetric and HMAC keys do not rotate automatically. Rotate them manually: create a new key and move the alias to it.
- **Deletion** has a waiting period of 7 to 30 days (default 30). Data under a deleted key is unrecoverable, so disable the key if in doubt.
- **Envelope encryption.** KMS encrypts at most 4 KB directly. For anything larger, `GenerateDataKey` returns a data key twice: in plaintext, and encrypted under the KMS key. The plaintext data key encrypts the data. The encrypted copy of the data key is stored next to the data.
- **Multi-Region keys** are KMS keys with the same key ID and key material in several Regions. Data encrypted in one Region can be decrypted in another without a cross-Region call. You create a primary key and replicate it yourself. An existing single-Region key cannot be converted. AWS managed keys are always single-Region.

**AWS CloudHSM** gives you single-tenant hardware security modules in your VPC. You manage the keys and users. AWS operates the hardware and cannot see the keys. Choose it over KMS only when the scenario demands dedicated, single-tenant HSMs under your exclusive control, or direct use of standard interfaces (PKCS #11, JCE). It costs more, and you operate the cluster.

AWS Secrets Manager and Parameter Store `SecureString` parameters encrypt values with KMS keys. With a customer managed key, a reader needs permission on the secret **and** `kms:Decrypt` on the key.

## Encrypting data in Amazon S3

| Option | Who holds the key | Choose it when |
|---|---|---|
| **SSE-S3** | Amazon S3 (the default for every new object) | Encryption at rest with no further requirements |
| **SSE-KMS** | KMS key, AWS managed or customer managed | You need control over who can decrypt, an audit trail of key use, or cross-account access |
| **DSSE-KMS** | KMS key, two independent layers of encryption | A compliance rule demands dual-layer encryption |
| **SSE-C** | You send the key with every request over HTTPS. S3 does not store it | You must supply and manage your own keys but want S3 to do the encryption. Blocked by default on new buckets, so it must be enabled explicitly |
| **Client-side encryption** | You, before upload | AWS must never see plaintext |

With SSE-KMS, every upload and download calls KMS. Each call costs money and counts against KMS request quotas. The caller needs `kms:GenerateDataKey` to upload and `kms:Decrypt` to download. An **S3 Bucket Key** makes S3 use a short-lived bucket-level key instead of calling KMS for every object, which reduces KMS request cost by up to 99 percent.

A bucket policy enforces choices: deny requests where `aws:SecureTransport` is `false` (HTTPS only), or deny `s3:PutObject` when the `s3:x-amz-server-side-encryption` header is not `aws:kms`.

## Encrypting existing EBS, RDS and EFS resources

Encryption is chosen at creation. An existing unencrypted resource cannot be switched in place.

| Resource | How to get it encrypted | Notes |
|---|---|---|
| Amazon EBS volume | Create a snapshot, copy the snapshot with encryption enabled (or create an encrypted volume from the snapshot), then swap the volume | **Encryption by default** is an account setting per Region that encrypts all new volumes and snapshot copies |
| Amazon RDS DB instance | Snapshot, copy it with encryption enabled, restore a new DB instance, repoint the application | Replicas and snapshots of an encrypted instance are always encrypted. An unencrypted instance cannot have an encrypted read replica |
| Amazon EFS file system | Create a new encrypted file system and copy the data (AWS DataSync) | In transit is separate: mount with TLS through the EFS mount helper |

Snapshots encrypted with an **AWS managed key** cannot be shared with another account. Copy the snapshot with a customer managed key, share the snapshot, and give the other account access to the key.

## Encryption in transit and ACM

| Fact about ACM | Detail |
|---|---|
| Public certificates | No charge with integrated services: Elastic Load Balancing, Amazon CloudFront, Amazon API Gateway |
| Renewal | Automatic for ACM-issued certificates that are in use and validated with **DNS**. Email validation needs a person to act at renewal |
| Imported certificates | ACM does not renew them. You import a new one before expiry |
| Regions | Certificates are regional. A load balancer needs a certificate in its own Region. **CloudFront needs it in US East (N. Virginia), `us-east-1`** |
| EC2 instances | A standard public ACM certificate cannot be installed on an instance, because its private key cannot be exported. Terminate TLS on a load balancer, or use an exportable certificate |
| Private certificates | From AWS Private CA, for internal names. Public browsers do not trust them |

A load balancer with an HTTPS listener decrypts traffic. "Encrypted end to end" needs TLS again to the targets, or a Network Load Balancer with a TCP listener that passes TLS through.

## Exam traps

- **"Enable encryption on the existing RDS instance or EBS volume."** Not possible. Snapshot, encrypted copy, restore.
- **SSE-S3 when the company must control or audit key usage.** That needs SSE-KMS, usually with a customer managed key.
- **An AWS managed key for cross-account access.** Its key policy cannot be changed. Use a customer managed key.
- **CloudHSM for any compliance requirement.** KMS already uses validated HSMs. CloudHSM is for single-tenant control and standard interfaces.
- **A second KMS key with the same alias in another Region.** Different key material cannot decrypt the data. Use a multi-Region key.
- **An ACM certificate in the load balancer's Region for CloudFront.** CloudFront only uses certificates from `us-east-1`.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "company must manage the key policy", "audit every use of the key" | SSE-KMS with a customer managed key |
| "dedicated single-tenant HSM", "PKCS #11" | AWS CloudHSM |
| "encrypt an existing unencrypted database" | Snapshot, encrypted copy, restore |
| "certificate must renew automatically" | ACM-issued certificate with DNS validation |
| "custom domain with HTTPS on CloudFront" | ACM certificate in `us-east-1` |

## Read more

- [AWS KMS keys](https://docs.aws.amazon.com/kms/latest/developerguide/concepts.html)
- [Rotate AWS KMS keys](https://docs.aws.amazon.com/kms/latest/developerguide/rotate-keys.html)
- [Protecting data with server-side encryption in Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/serv-side-encryption.html)
- [Amazon EBS encryption](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-encryption.html)
- [Encrypting Amazon RDS resources](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Overview.Encryption.html)
- [Managed certificate renewal in ACM](https://docs.aws.amazon.com/acm/latest/userguide/managed-renewal.html)
