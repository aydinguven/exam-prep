---
id: sec-apps
title: Protecting applications
domain: secure
competency: sec-apps
order: 4
minutes: 16
---

## The idea

The network controls of the previous lesson decide which packets reach an application. They do not look inside an HTTP request, they do not know who the user is, and they do not notice a stolen access key. AWS has a separate service for each of those gaps, and the exam tests whether you can match a threat to the right one. The descriptions sound alike, so learn each service by **what it looks at** and **what it produces**.

## Filtering at the edge

| | AWS WAF | Shield Standard | Shield Advanced |
|---|---|---|---|
| Protects against | Layer 7 attacks: SQL injection, cross-site scripting, bad bots, HTTP floods | Common network and transport layer DDoS attacks | Larger and more complex DDoS attacks, including application layer |
| How you get it | You create a web ACL and associate it | Automatic for every AWS customer, no charge | Paid subscription; you choose the resources to protect |
| Extras | Managed rule groups, custom rules, rate-based rules | None | Shield Response Team (needs Business or Enterprise Support), cost protection for scaling charges caused by an attack, attack visibility |

**Where AWS WAF attaches**: Amazon CloudFront distributions, Application Load Balancers, Amazon API Gateway REST APIs, AWS AppSync GraphQL APIs, Amazon Cognito user pools and a few others. It does **not** attach to a Network Load Balancer or directly to an EC2 instance. A web ACL for CloudFront is created in US East (N. Virginia). Current documentation calls the web ACL a "protection pack (web ACL)".

**Rule types in a web ACL**:

| Rule | Use |
|---|---|
| AWS Managed Rules rule groups | Ready-made protection (core rule set, SQL database, known bad inputs, IP reputation, Bot Control). Least effort |
| Custom rules | Match IP sets, countries (geo match), headers, strings, request size |
| Rate-based rules | Block a source that sends more than a limit of requests in the evaluation window (5 minutes by default) |

**Shield Advanced** can protect CloudFront distributions, Amazon Route 53 hosted zones, AWS Global Accelerator standard accelerators, Elastic IP addresses and Elastic Load Balancing load balancers.

**AWS Firewall Manager** does not filter anything itself. It applies WAF rules, Shield Advanced protection, security group policies and AWS Network Firewall policies across all accounts of an organization. New accounts and new resources are covered automatically. It requires AWS Organizations and AWS Config.

## Signing users in with Amazon Cognito

| | User pool | Identity pool |
|---|---|---|
| Question it answers | Who is this user? (authentication) | What may this user do in AWS? (authorization) |
| What you get | A user directory with sign-up, sign-in and MFA; JSON web tokens (JWTs) | Temporary AWS credentials for an IAM role |
| Sign-in sources | Its own directory, social providers, SAML and OIDC providers | Tokens from a user pool, social or SAML or OIDC providers; also unauthenticated guests |
| Typical use | Authorizer for API Gateway, authentication on an Application Load Balancer | A mobile app uploads directly to Amazon S3 or reads Amazon DynamoDB |

They are often combined: sign in with a user pool, then exchange the token in an identity pool for AWS credentials. Cognito is for the users of *your application*. Workforce access to AWS accounts is AWS IAM Identity Center.

## Storing application secrets

Compute gets AWS permissions from IAM roles. Secrets are for everything a role cannot do: database passwords, third-party API keys.

| | AWS Secrets Manager | Systems Manager Parameter Store |
|---|---|---|
| Built for | Secrets | Configuration values and secrets (`SecureString`) |
| Automatic rotation | **Yes**: managed by the service for some secrets (such as the RDS master user password), otherwise through an AWS Lambda rotation function | **No** built-in rotation |
| Replication to other Regions | Yes | No |
| Maximum value size | 65,536 bytes | 4 KB standard, 8 KB advanced |
| Cost | Per secret and per API call | Standard parameters have no additional charge |

"Rotate automatically" means Secrets Manager. "Store configuration and a few encrypted values at the lowest cost, no rotation" means Parameter Store. When Amazon RDS manages the master user password in Secrets Manager, it rotates it every seven days by default.

## Detecting and recording

| Service | Looks at | Produces |
|---|---|---|
| Amazon GuardDuty | CloudTrail events, VPC Flow Logs, DNS query logs (it reads them itself; you do not enable them) | **Threat** findings: compromised instances, stolen credentials, crypto mining, unusual API calls |
| Amazon Inspector | EC2 instances, container images in Amazon ECR, Lambda functions | **Vulnerability** findings: known CVEs in software, unintended network exposure |
| Amazon Macie | Objects in Amazon S3 | **Sensitive data** findings: personal data, credentials; also bucket security posture |
| AWS Security Hub (the posture checks are now named Security Hub CSPM) | Findings from the services above and from partners; its own checks against standards (AWS Foundational Security Best Practices, CIS, PCI DSS) | One **aggregated** view and a security score |
| Amazon Detective | CloudTrail, VPC Flow Logs and GuardDuty findings, as a graph over time | **Investigation**: root cause and scope of a finding |
| AWS Config | Resource configurations | Configuration **history**, and compliance against rules ("is every volume encrypted?") |
| AWS CloudTrail | API calls | **Who did what, when, from where**. Event history keeps 90 days of management events; a trail delivers to S3 for longer |

None of the detection services blocks anything. To react automatically, send findings through Amazon EventBridge to a Lambda function or another target. AWS Config can also fix what it finds: a rule can have a **remediation action**, an AWS Systems Manager Automation runbook that corrects the noncompliant resource, started by hand or automatically.

**CloudTrail event types.** A trail logs **management events** by default: control plane calls such as creating a bucket or changing a security group. **Data events** are the high-volume calls on the data itself: Amazon S3 object-level calls (`GetObject`, `PutObject`, `DeleteObject`), Lambda function invocations and Amazon DynamoDB item-level calls. They are not logged by default and cost extra. "Who read or deleted this object" needs data events for that bucket. **CloudTrail Insights** reports unusual API call rates and error rates.

## Exam traps

- **AWS WAF on a Network Load Balancer.** Not supported. Put CloudFront or an Application Load Balancer in front, or use Shield and network controls for layer 4.
- **Shield to stop SQL injection, or WAF to stop a SYN flood.** Shield is for DDoS attacks. WAF reads HTTP requests.
- **Shield Standard needs enabling.** It is always on. Only Shield Advanced is a subscription.
- **An identity pool to give users a sign-up page.** The directory and the sign-in are the user pool. The identity pool only hands out AWS credentials.
- **Parameter Store with "automatic rotation".** Rotation is the Secrets Manager feature.
- **GuardDuty to find vulnerabilities, or Inspector to find attacks in progress.** GuardDuty detects threats from activity. Inspector scans software for weaknesses.
- **Macie for data in Amazon RDS or Amazon EBS.** Macie examines S3 only.
- **AWS Config to find who deleted a resource.** Config shows that the configuration changed. Who made the call is in CloudTrail.
- **Security Hub or Firewall Manager as the detector or the filter.** Both sit on top of other services.
- **A default trail to see who read an S3 object.** Object-level calls are data events and must be turned on.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "SQL injection", "cross-site scripting", "common web exploits" | AWS WAF with AWS Managed Rules |
| "too many requests from a single IP address" | WAF rate-based rule |
| "block requests from certain countries" | WAF geo match rule, or CloudFront geographic restrictions |
| "SYN flood", "UDP reflection" | Shield Standard, already on |
| "access to DDoS experts", "protection from attack-related charges" | Shield Advanced |
| "apply the same WAF rules in all accounts, including new ones" | Firewall Manager |
| "sign up and sign in", "social identity providers", "JWT" | Cognito user pool |
| "temporary AWS credentials for app users", "guest access" | Cognito identity pool |
| "rotate database credentials automatically" | Secrets Manager |
| "detect compromised instances or credentials" | GuardDuty |
| "scan for software vulnerabilities" | Inspector |
| "find personally identifiable information in S3" | Macie |
| "single view of findings", "check against best practice standards" | Security Hub |
| "investigate the root cause of a finding" | Detective |
| "who downloaded or deleted objects in the bucket" | CloudTrail data events |
| "noncompliant resources must be corrected automatically" | AWS Config rule with automatic remediation |

## Read more

- [Resources that you can protect with AWS WAF](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works-resources.html)
- [How AWS Shield and Shield Advanced work](https://docs.aws.amazon.com/waf/latest/developerguide/ddos-overview.html)
- [What is Amazon Cognito?](https://docs.aws.amazon.com/cognito/latest/developerguide/what-is-amazon-cognito.html)
- [Rotate AWS Secrets Manager secrets](https://docs.aws.amazon.com/secretsmanager/latest/userguide/rotating-secrets.html)
- [GuardDuty foundational data sources](https://docs.aws.amazon.com/guardduty/latest/ug/guardduty_data-sources.html)
- [What is Amazon Inspector?](https://docs.aws.amazon.com/inspector/latest/user/what-is-inspector.html)
