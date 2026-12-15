---
id: sec-iam
title: IAM users, groups, roles and policies
domain: secure
competency: sec-iam
order: 1
minutes: 18
---

## The idea

Every request to AWS comes from a **principal**: a user, a role or an AWS service. AWS checks the request against policies before anything happens. AWS Identity and Access Management (IAM) answers two questions: who is calling (authentication), and is this action on this resource allowed (authorization).

The mental model for the exam has three parts:

- **Identities**: users for long-term credentials, groups to attach policies to many users, roles for temporary credentials.
- **Policies**: JSON documents that allow or deny actions. Nothing is allowed until a policy allows it.
- **Evaluation**: an explicit deny always wins, then an allow is needed, otherwise the request is denied.

Most IAM questions come down to one rule. Prefer a **role with temporary credentials** to anything that stores a long-lived secret. And grant only the actions and resources the task needs (least privilege).

## Users, groups and roles

| Identity | Credentials | Use it for | Notes |
|---|---|---|---|
| Root user | Email and password, optional access keys | The few tasks only root can do (for example closing the account or changing the root email address) | Enable multi-factor authentication (MFA), delete root access keys, do not use it day to day |
| IAM user | Password and/or access keys, long-lived | A person or legacy application that cannot use a role or federation | One user per person, MFA for console access |
| IAM group | None | Attaching the same policies to many users | Not a principal: a group cannot be named in a resource policy and cannot assume a role. Groups cannot contain groups |
| IAM role | Temporary, issued by AWS Security Token Service (AWS STS) | AWS services, applications on compute, cross-account access, federated users | Has a trust policy (who may assume it) and permissions policies (what it may do) |

How compute gets a role:

| Where the code runs | How the role is attached |
|---|---|
| Amazon EC2 | **Instance profile**, a container for one role. Credentials come from the instance metadata service and rotate automatically |
| AWS Lambda | Execution role |
| Amazon ECS | Task role (per task), separate from the task execution role that pulls images and writes logs |

`AssumeRole` returns an access key ID, a secret access key and a session token. A session lasts from 15 minutes up to the role's maximum session duration, which can be set from 1 hour to 12 hours. While a principal uses a role, it has only the role's permissions, not its own.

## Policy types

| Policy type | Attached to | Grants permissions? | Purpose |
|---|---|---|---|
| Identity-based policy | User, group or role | Yes | What this identity may do. AWS managed, customer managed or inline |
| Resource-based policy | A resource (S3 bucket, SQS queue, KMS key, Lambda function, the trust policy of a role) | Yes | Who may use this resource. Has a `Principal` element and can name other accounts |
| Permissions boundary | User or role | No | The maximum that identity-based policies can grant to that identity |
| Service control policy (SCP) | Organization root, OU or account | No | The maximum for every principal in member accounts |

A **permissions boundary** is the usual answer to this scenario: developers must be able to create roles for their applications, but those roles must never get more than a fixed set of permissions. A condition in the developers' own policy makes every role they create carry the boundary. The role can then do only what both its identity-based policy and the boundary allow (the intersection of the two).

A policy statement the exam expects you to read:

```json
{
  "Effect": "Deny",
  "Action": "ec2:TerminateInstances",
  "Resource": "*",
  "Condition": { "BoolIfExists": { "aws:MultiFactorAuthPresent": "false" } }
}
```

This denies termination to any caller who did not sign in with MFA. Other condition keys that appear in scenarios: `aws:SourceIp`, `aws:SecureTransport` (require HTTPS), `aws:PrincipalOrgID` (caller belongs to your organization), `aws:RequestedRegion`.

**Attribute-based access control (ABAC)** grants access by comparing tags instead of naming resources. One policy allows an action when the tag on the resource equals the tag on the caller, for example `aws:ResourceTag/project` and `aws:PrincipalTag/project`. A new project then needs new tags, not a new policy. With role-based access control, each job function has its own policy that lists resources, and every new resource means a policy change.

## How a request is evaluated

1. Everything starts as denied (**implicit deny**).
2. If any applicable policy has an **explicit deny**, the request is denied. Nothing overrides it.
3. If the account is in an organization, an SCP must allow the action.
4. A resource-based policy or an identity-based policy must **allow** it.
5. If a permissions boundary is present, it must also allow it.

| Situation | What is needed |
|---|---|
| Same account | An allow in the identity-based policy **or** in the resource-based policy is enough |
| Different accounts | An allow in the caller's identity-based policy **and** an allow in the resource-based policy of the other account (or a role in that account that the caller assumes) |
| Identity policy allows, boundary does not | Denied |
| Identity policy allows, SCP does not | Denied, even for an administrator of the member account |

## Least privilege, Access Analyzer and shared responsibility

**IAM Access Analyzer** helps reach least privilege without guessing:

| Feature | What it tells you |
|---|---|
| External access findings | Which resources (S3 buckets, IAM roles, KMS keys, Lambda functions, SQS queues, secrets) are shared with a principal outside your account or organization |
| Unused access findings | Roles, access keys, passwords and permissions that have not been used |
| Policy generation | A policy built from the actions a principal actually called, according to AWS CloudTrail |
| Policy validation | Errors, security warnings and suggestions before you save a policy |

The **credential report** lists every user with the state of passwords, access keys and MFA.

The **shared responsibility model** decides who must do what. AWS is responsible for security *of* the cloud: facilities, hardware, the hypervisor, and the software of managed services. The customer is responsible for security *in* the cloud: IAM configuration, data, encryption choices, security groups, and the guest operating system on EC2. On Amazon RDS, AWS patches the database engine and the host. On EC2, you patch the operating system.

## Exam traps

- **Access keys on an EC2 instance, in code or in an AMI.** Always wrong when a role can be used, even if the keys are encrypted or rotated.
- **"Attach a policy to the group so the group can access the bucket from another account."** Groups are not principals. A resource policy names an account, a user, a role or a service.
- **A permissions boundary or an SCP "grants" access.** Neither grants anything. An identity-based or resource-based policy must still allow the action.
- **Using the root user for administration.** Create an administrative identity instead. Root keeps MFA and is used only for root-only tasks.
- **Confusing the ECS task role with the task execution role.** The application's AWS calls use the task role.
- **"AWS is responsible for patching the EC2 operating system."** Not on EC2. AWS patches the infrastructure and managed services only.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "application on EC2 needs access to", "no long-term credentials" | IAM role through an instance profile |
| "developers must create roles but must not exceed" | Permissions boundary |
| "must sign in with MFA before deleting" | Condition `aws:MultiFactorAuthPresent` |
| "one policy for all current and future projects", "access based on tags" | ABAC: compare `aws:PrincipalTag` with `aws:ResourceTag` |
| "find resources shared outside the account", "unintended public or cross-account access" | IAM Access Analyzer external access findings |
| "remove permissions that are not used" | Access Analyzer unused access, last accessed information, policy generation |
| "which users have no MFA or old access keys" | IAM credential report |
| "user has an allow but still gets access denied" | An explicit deny, an SCP or a permissions boundary |
| "who is responsible for" | Shared responsibility model: customer owns data, IAM, guest OS |

## Read more

- [Policy evaluation logic](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html)
- [Identity-based policies and resource-based policies](https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies_identity-vs-resource.html)
- [Permissions boundaries for IAM entities](https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies_boundaries.html)
- [IAM roles for Amazon EC2](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html)
- [Security best practices in IAM](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [Using IAM Access Analyzer](https://docs.aws.amazon.com/IAM/latest/UserGuide/what-is-access-analyzer.html)
