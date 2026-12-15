---
id: cost-compute
title: Compute cost and cost tools
domain: cost
competency: cost-compute
order: 2
minutes: 15
---

## The idea

The same Amazon EC2 instance has several prices. You pay less when you give AWS something: a **commitment** (one or three years) or **flexibility** (AWS may take the capacity back). The exam describes a workload and expects you to match it to a purchase option:

- Steady and predictable for years: commit (Savings Plans, Reserved Instances).
- Interruptible and fault tolerant: Spot Instances.
- Short, spiky or unknown: On-Demand, or no servers at all.

Before buying anything, make the workload smaller: right-size it, stop it when nobody uses it, and choose the cheaper processor.

## Purchase options

| Option | You give | You get | Fits |
|---|---|---|---|
| On-Demand | Nothing | Full price, per-second billing | Short, unpredictable or new workloads |
| Savings Plans | Spend per hour for 1 or 3 years | Discount on usage up to the commitment | Steady usage that may change shape |
| Reserved Instances | Instance attributes for 1 or 3 years | Discount; capacity only if zonal | Steady usage with fixed attributes |
| Spot Instances | AWS can reclaim with a two-minute notice | Largest discount, no commitment | Batch, CI, stateless and fault-tolerant work |
| Dedicated Hosts | Pay for a whole physical server | Visibility of sockets and cores | Bring-your-own licences bound to sockets or cores |
| Dedicated Instances | Per-instance premium | Hardware not shared with other customers | Isolation rule without licence needs |
| On-Demand Capacity Reservations | Pay On-Demand rate, used or not | Guaranteed capacity in one Availability Zone, no term | Capacity must be available for an event or a recovery |

**Savings Plans**

| | Compute Savings Plans | EC2 Instance Savings Plans |
|---|---|---|
| Applies to | EC2 in any family, size, Region, operating system and tenancy, plus AWS Fargate and AWS Lambda | One instance family in one Region; any size, operating system and tenancy |
| Discount | Lower | Higher |

**Reserved Instances**

| | Standard | Convertible |
|---|---|---|
| Change family, operating system or tenancy | No | Yes, by exchange |
| Sell in the Reserved Instance Marketplace | Yes | No |
| Discount | Higher | Lower |

A **regional** Reserved Instance applies in any Availability Zone of the Region. Within its instance family it is size flexible (Linux, default tenancy). But it reserves no capacity. A **zonal** one reserves capacity in one Availability Zone and applies only to that zone and size. Payment is All Upfront, Partial Upfront or No Upfront. The more you pay upfront, the larger the discount. Savings Plans never reserve capacity. To get a discount and a capacity guarantee without a zonal Reserved Instance, combine a Savings Plan with a Capacity Reservation.

## Spot Instances and mixed fleets

Spot Instances are spare capacity. Amazon EC2 can interrupt them with a **two-minute interruption notice**, so the workload must tolerate losing a node: checkpoint, retry, or run behind a queue. Do not put a database or a single stateful server on Spot.

Reduce interruptions by being flexible: many instance types and all Availability Zones. A Spot Fleet or EC2 Fleet requests capacity across those pools with an **allocation strategy**:

| Strategy | Chooses pools by |
|---|---|
| price-capacity-optimized (recommended) | Interruption risk and price together |
| capacity-optimized | Available capacity only |
| lowest-price | Price only; highest interruption risk |

An Auto Scaling group with a **mixed instances policy** combines options in one group. It keeps an On-Demand base capacity (covered by a Savings Plan). Above the base, it splits the extra capacity between On-Demand and Spot by percentage. This is the usual answer for a web tier that needs a guaranteed minimum and cheap burst capacity.

## Using less compute

| Option | What it does |
|---|---|
| AWS Compute Optimizer | Analyses utilisation metrics and recommends instance types and sizes for EC2, Auto Scaling groups, EBS volumes, Lambda functions and Fargate services |
| AWS Trusted Advisor | Automatic checks of the account in six categories: cost optimization, performance, security, fault tolerance, service limits and operational excellence. Cost checks include low-utilisation instances, idle load balancers, unassociated Elastic IP addresses and underutilised EBS volumes. The service limits checks flag usage above 80 percent of a quota. The full set of checks needs a higher AWS Support plan (Business Support+ or above; older material says Business or Enterprise) |
| AWS Graviton | Arm-based instances with better price performance; the software must run on arm64 |
| Scheduling | Stop development and test instances at night and at weekends, or scale an Auto Scaling group to zero on a schedule. A stopped instance pays only for its EBS volumes |
| Hibernation | Saves RAM to the encrypted EBS root volume. No instance charge while stopped, and processes resume without a long warm-up |

Choosing the service is a cost decision too:

| Service | Billing | Cheapest when |
|---|---|---|
| AWS Lambda | Per request and duration | Intermittent or event-driven work that finishes within Lambda's maximum run time (30 minutes; 15 in older material) |
| AWS Fargate | vCPU and memory while the task runs | Containers without a cluster to manage, variable load |
| Amazon EC2 | Per instance, running or idle | Steady, well-utilised load, with commitments or Spot |

For load balancers, pick by layer, then use as few as possible. An Application Load Balancer (layer 7) routes HTTP by host and path, so one can serve many applications. A Network Load Balancer (layer 4) handles TCP and UDP with static IP addresses. A Gateway Load Balancer (layer 3) sits in front of third-party virtual appliances. Every load balancer bills per hour plus usage, also when idle.

## Cost management tools

| Tool | Answers |
|---|---|
| AWS Cost Explorer | Where did the money go, and what is the forecast? Graphs, filters, Savings Plans and Reserved Instance recommendations |
| AWS Budgets | Tell me, or act, when actual or forecasted cost or usage crosses a threshold I set |
| AWS Cost Anomaly Detection | Tell me about unusual spend that I did not define a threshold for (machine learning) |
| AWS Cost and Usage Report | The most detailed line items, delivered to Amazon S3 for analysis with Amazon Athena |
| AWS License Manager | Am I within my software licences? Tracks licences by vCPU, core, socket or machine across accounts and on-premises servers, with hard or soft limits. Often used together with Dedicated Hosts |
| Cost allocation tags | Split cost by project or team. Tags must be activated in the Billing console before they show up |
| Consolidated billing (AWS Organizations) | One bill for all accounts, combined usage for volume discounts, shared Reserved Instance and Savings Plans discounts |

## Exam traps

- **Spot for anything that cannot be interrupted.** The discount is the largest, but a stateful database or a job that cannot restart fails the requirement.
- **Standard Reserved Instances when the family may change.** They cannot be exchanged. Use Convertible Reserved Instances or a Compute Savings Plan.
- **EC2 Instance Savings Plans for a move to Fargate or Lambda.** Only Compute Savings Plans cover those.
- **A regional Reserved Instance or a Savings Plan as a capacity guarantee.** Neither reserves capacity. Zonal Reserved Instances and Capacity Reservations do.
- **Dedicated Instances for per-socket or per-core licences.** Only Dedicated Hosts show sockets and cores.
- **Budgets to find an unexpected spike.** Budgets needs a threshold you chose. Unknown spikes are Cost Anomaly Detection.
- **Cost Explorer for the most granular data.** That is the Cost and Usage Report.
- **Lambda for a job that runs for hours.** A Lambda invocation has a maximum run time (30 minutes in the current documentation, 15 for years before). Use Fargate or EC2.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "steady state", "runs 24/7 for the next three years" | Savings Plan or Reserved Instances |
| "may change instance family or move to containers" | Compute Savings Plan |
| "can be interrupted", "fault tolerant", "batch" | Spot Instances |
| "existing per-core licences" | Dedicated Hosts |
| "track licence use across accounts and enforce the licence count" | AWS License Manager |
| "must be able to launch in this Availability Zone during the event" | On-Demand Capacity Reservation |
| "used only during business hours" | Schedule stop and start |
| "over-provisioned", "recommend instance types" | Compute Optimizer |
| "alert when forecasted spend exceeds" | AWS Budgets |
| "charge back each department" | Cost allocation tags |

## Read more

- [Savings Plans types](https://docs.aws.amazon.com/savingsplans/latest/userguide/plan-types.html)
- [Types of Reserved Instances](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/reserved-instances-types.html)
- [Spot Instance interruption notices](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/spot-instance-termination-notices.html)
- [Auto Scaling groups with multiple instance types and purchase options](https://docs.aws.amazon.com/autoscaling/ec2/userguide/ec2-auto-scaling-mixed-instances-groups.html)
- [Amazon EC2 Dedicated Hosts](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/dedicated-hosts-overview.html)
- [Managing your costs with AWS Budgets](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html)
