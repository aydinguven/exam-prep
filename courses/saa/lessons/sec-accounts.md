---
id: sec-accounts
title: Multiple accounts, federation and cross-account access
domain: secure
competency: sec-accounts
order: 2
minutes: 18
---

## The idea

An AWS account is the strongest isolation boundary AWS offers. Companies therefore run many accounts (production, development, security, one per team) and then face three problems:

1. **Govern** all accounts from one place: what may never happen anywhere.
2. **Sign people in** once with the identities the company already has, instead of creating IAM users in every account.
3. **Share** access and resources between accounts without copying credentials.

AWS Organizations and AWS Control Tower govern. AWS IAM Identity Center and federation sign people in. Cross-account roles, resource-based policies and AWS Resource Access Manager (AWS RAM) share.

## Governing accounts: Organizations, SCPs and Control Tower

**AWS Organizations** groups accounts under one **management account**. Accounts are arranged in **organizational units (OUs)** below the root. You get consolidated billing and policies that apply to an OU or account.

A **service control policy (SCP)** sets the maximum permissions for the accounts it is attached to.

| An SCP does | An SCP does not |
|---|---|
| Limit every IAM user and role in member accounts, including the member account's root user | Grant any permission. An identity-based or resource-based policy must still allow the action |
| Apply to all accounts below the root or OU it is attached to | Affect users or roles in the management account |
| Block an action even for an account administrator | Affect service-linked roles |

Two details decide questions. An explicit deny in an SCP at any level above an account blocks the action. And an action must be allowed at every level, from the root down to the account. This is why Organizations attaches the `FullAWSAccess` SCP everywhere by default. Most designs keep it and add deny statements: deny leaving the organization, deny disabling AWS CloudTrail, deny Regions that are not approved.

**AWS Control Tower** builds and maintains a multi-account environment (a **landing zone**) on top of Organizations, so you do not assemble it yourself.

| Control Tower piece | What it is |
|---|---|
| Landing zone | The baseline: OUs, a log archive account, an audit account, IAM Identity Center, centralized CloudTrail and AWS Config |
| Controls (guardrails) | Preventive (implemented with SCPs), detective (AWS Config rules), proactive (checks on AWS CloudFormation resources before they are created) |
| Account Factory | A template to provision new accounts that are already compliant |

Choose Control Tower for "a new multi-account environment with best practices and the least effort". Choose an SCP for one specific restriction in existing accounts.

**AWS Service Catalog** is for standard builds, not restrictions. A central team publishes approved products (AWS CloudFormation templates, for example a standard VPC or database) in portfolios and shares the portfolios with other accounts or the whole organization. Users there launch the products self-service. A launch constraint names an IAM role that Service Catalog uses to create the resources, so the users' own permissions can stay minimal.

## Signing people in: Identity Center, federation and directories

| Requirement | Answer |
|---|---|
| Workforce users need single sign-on to many AWS accounts and business applications | **IAM Identity Center** with permission sets assigned to users or groups per account |
| The company already has an identity provider (Okta, Microsoft Entra ID, on-premises Active Directory) | Connect it to Identity Center as the identity source. Do not create IAM users |
| One account, a SAML 2.0 identity provider, no Identity Center | IAM SAML federation: an IAM identity provider plus roles assumed with `AssumeRoleWithSAML` |
| Users of a mobile or web application sign in with a social or OIDC provider | Amazon Cognito (web identity federation), not IAM users |

Federate when identities already exist somewhere else, when there are many users, or when access must end as soon as the person leaves the company directory. Federated users get **temporary credentials through roles**. Nothing long-lived is created in AWS.

Identity Center can use its own directory, an external SAML 2.0 identity provider, or Active Directory through AWS Directory Service.

| AWS Directory Service option | What it is | Choose it when |
|---|---|---|
| **AWS Managed Microsoft AD** | Real Microsoft Active Directory run by AWS in your VPC | You need AD in the cloud, a **trust** with an on-premises AD, or AD-aware workloads such as Amazon FSx for Windows File Server or Amazon RDS for SQL Server |
| **AD Connector** | A proxy that forwards authentication requests to your on-premises AD. No directory data is stored in AWS | Users must keep signing in with existing on-premises credentials and you do not want a second directory. Needs network connectivity (VPN or AWS Direct Connect) to the domain controllers |
| **Simple AD** | A standalone, low-cost directory based on Samba 4 | A small directory with basic AD features. No trust relationships, no MFA, and not supported as an Identity Center source |

## Access across accounts

| Method | How it works | Choose it when |
|---|---|---|
| **Cross-account IAM role** | A role in the target account trusts the source account (or one principal in it). The caller needs `sts:AssumeRole` in its own account | The target service has no resource-based policies (Amazon EC2, for example), or you want one audited entry point for administrators |
| **Resource-based policy** | The policy on the bucket, queue, key or function names the other account or principal | The caller must keep its own permissions at the same time, for example to copy from a bucket in its account to a bucket in another |
| **AWS RAM** | Share a supported resource with accounts, OUs or the whole organization | Sharing infrastructure: VPC subnets, transit gateways, Amazon Route 53 Resolver rules, AWS License Manager configurations |

Rules that apply to all of them:

- Cross-account access needs **both sides**: the resource side (trust policy or resource policy) and an identity-based policy in the caller's account.
- When a principal assumes a role, it gives up its own permissions for that session. With a resource-based policy it keeps them.
- For a **third party** that accesses your account, require an **external ID** in the role's trust policy. It prevents the confused deputy problem.
- To open a resource to your whole organization without listing account IDs, use the condition key `aws:PrincipalOrgID`.
- AWS RAM inside an organization (with sharing enabled) needs no invitations.

A trust policy for a third party:

```json
{
  "Effect": "Allow",
  "Principal": { "AWS": "arn:aws:iam::111122223333:root" },
  "Action": "sts:AssumeRole",
  "Condition": { "StringEquals": { "sts:ExternalId": "unique-id-from-vendor" } }
}
```

## Exam traps

- **"Attach an SCP that allows the action" to give access.** SCPs never grant. The principal still needs an IAM allow.
- **Using an SCP to restrict the management account.** SCPs do not apply there. Keep workloads out of the management account.
- **Creating IAM users in every account for employees.** With a company directory and many accounts the answer is Identity Center or federation.
- **Simple AD for a trust with on-premises AD, or as an Identity Center source.** Neither is supported. Use AWS Managed Microsoft AD or AD Connector.
- **VPC peering to let other accounts use a subnet.** Sharing subnets of one VPC is AWS RAM (VPC sharing).
- **A role when the caller must read in one account and write in another in one operation.** A role session has only the role's permissions. Use a resource-based policy.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "prevent all accounts in an OU from", "even administrators must not" | SCP with a deny |
| "set up a governed multi-account environment quickly", "landing zone", "guardrails" | AWS Control Tower |
| "teams launch only pre-approved, standardized resources, self-service" | AWS Service Catalog |
| "single sign-on to all accounts", "permission sets" | IAM Identity Center |
| "trust relationship with on-premises Active Directory" | AWS Managed Microsoft AD |
| "forward authentication to on-premises AD without storing directory data in the cloud" | AD Connector |
| "third-party vendor needs access to our account" | Cross-account role with external ID |
| "share a subnet or transit gateway with other accounts" | AWS RAM |
| "allow every account in the organization to read the bucket" | Bucket policy with `aws:PrincipalOrgID` |

## Read more

- [Service control policies (SCPs)](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html)
- [What is AWS Control Tower?](https://docs.aws.amazon.com/controltower/latest/userguide/what-is-control-tower.html)
- [What is IAM Identity Center?](https://docs.aws.amazon.com/singlesignon/latest/userguide/what-is.html)
- [Which AWS Directory Service option to choose](https://docs.aws.amazon.com/directoryservice/latest/admin-guide/what_is.html)
- [Cross-account resource access in IAM](https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies-cross-account-resource-access.html)
- [What is AWS Resource Access Manager?](https://docs.aws.amazon.com/ram/latest/userguide/what-is.html)
