---
id: res-scaling
title: Load balancing and Auto Scaling
domain: resilient
competency: res-scaling
order: 2
minutes: 22
---

## The idea

One server is a single point of failure and has a fixed size. The resilient design is a fleet of identical servers in several Availability Zones, with two managed parts around it. **Elastic Load Balancing** gives clients one stable entry point, spreads requests over the healthy servers and stops sending to the unhealthy ones. **Amazon EC2 Auto Scaling** keeps the right number of servers running: it replaces failed ones and adds or removes capacity as load changes.

**Vertical scaling** means a bigger instance: it needs a restart, has an upper limit and is still one point of failure. **Horizontal scaling** means more instances: no downtime, but the application must be stateless. The exam prefers it unless the software cannot run on more than one node.

## Choosing a load balancer

| | Application Load Balancer (ALB) | Network Load Balancer (NLB) | Gateway Load Balancer (GWLB) |
|---|---|---|---|
| Layer | 7: HTTP, HTTPS, gRPC | 4: TCP, UDP, TLS | 3: all IP packets |
| Routing | Path, host name, HTTP header, query string | By port, to a target group | To a fleet of virtual appliances (GENEVE, port 6081) |
| Address | DNS name, IP addresses change | One static IP per Availability Zone, optionally an Elastic IP | Reached through Gateway Load Balancer endpoints |
| Also | AWS WAF, authentication with Amazon Cognito or OIDC, redirects, Lambda functions as targets | Very high throughput at low latency, AWS PrivateLink endpoint services, an ALB as target | Inspection by third-party firewalls and intrusion detection systems |

Features that apply to several types:

- **Health checks**: the load balancer probes each target and routes only to healthy ones.
- **TLS termination**: ALB (HTTPS listener) and NLB (TLS listener) hold certificates from AWS Certificate Manager and can serve several certificates on one listener with SNI. A plain TCP listener on an NLB passes encrypted traffic through to the targets.
- **Sticky sessions**: an ALB binds a client to one target with a cookie, an NLB by source IP. The session still dies with the instance.
- **Cross-zone load balancing**: each load balancer node spreads traffic over targets in all enabled zones, not only its own. It is on by default for an ALB, and off by default for NLB and GWLB.
- **Deregistration delay** (connection draining): a target that is being removed gets no new requests and keeps its in-flight requests for 300 seconds by default.

An ALB has no fixed IP address. When a scenario needs both HTTP routing and static IPs, put an NLB in front of the ALB or use AWS Global Accelerator.

## EC2 Auto Scaling groups

An Auto Scaling group launches instances from a **launch template** into the subnets you list, and balances them across Availability Zones. The template is versioned and holds the AMI, instance type, security groups and user data. Launch configurations are the legacy form. Three numbers set the limits of the group: **minimum**, **desired capacity** and **maximum**. Scaling policies move the desired capacity between the other two.

| Policy | How it works | Choose when |
|---|---|---|
| Target tracking | You give a metric and a target value, for example average CPU at 50 percent. The group adds or removes capacity to hold it. | The default answer, and the least effort |
| Step scaling | Your own CloudWatch alarm, with different adjustments for different sizes of breach | You need to react harder to a large breach |
| Simple scaling | One alarm, one adjustment, then a wait for the cooldown (300 seconds by default) | Legacy; step or target tracking is better |
| Scheduled scaling | Sets minimum, desired or maximum at a time you give, once or recurring | The load change is known in advance |
| Predictive scaling | Forecasts load from the metric history and launches capacity ahead of it | Load follows a daily or weekly cycle and instances are slow to start |

More features that appear as answers:

| Feature | What it is for |
|---|---|
| Health check type | By default the group replaces an instance only when its EC2 status checks fail. Add **ELB health checks** so that an instance whose application fails the load balancer's probe is replaced too. |
| Health check grace period | Time after launch in which failed health checks are ignored, so that a booting instance is not terminated |
| Instance warm-up | Time until a new instance counts towards the group's metrics, so that the group does not add more than it needs |
| Lifecycle hook | Holds an instance in a wait state at launch or before termination (one hour by default) so that you can run an action: install software, or copy logs off the instance |
| Warm pool | Instances that are already initialised and kept stopped, ready to enter service quickly. You pay for their volumes, not for compute. |
| Instance refresh | A rolling replacement of the instances after a new launch template version or AMI, with a minimum healthy percentage |

## Scaling a worker tier on a queue

Workers that read from an Amazon Simple Queue Service (Amazon SQS) queue should scale on the work that is waiting, not on CPU. The number of messages alone is a poor target, because it ignores how many workers already run. The documented metric is **backlog per instance**: visible messages divided by running instances, in a target tracking policy. The target is the backlog one instance can clear within the acceptable delay.

## Other services, and session state

**Application Auto Scaling** is the same idea for other resources: Amazon ECS services, DynamoDB tables, Aurora replicas, Lambda provisioned concurrency and more. **AWS Auto Scaling** manages scaling for several such resources in one scaling plan.

A fleet scales in as well as out, so nothing a user needs may live on one instance. Put session data in Amazon ElastiCache or DynamoDB and uploaded files in Amazon S3 or Amazon EFS. Any instance can then serve any request.

## Exam traps

- **ALB when the client needs a fixed IP address, or the protocol is not HTTP.** Static IPs, UDP and plain TCP belong to the NLB.
- **NLB for routing by URL path or host name.** Layer 4 does not see the request. That is the ALB.
- **Sticky sessions to fix lost sessions.** They hide the problem until the instance is terminated. Move the state out.
- **The application has crashed, the instance runs, nothing replaces it.** The group uses EC2 health checks only. Turn on ELB health checks.
- **A lifecycle hook to speed up scaling.** A hook adds time. Slow starts are solved with a prepared AMI, a warm pool, or scheduled and predictive scaling.
- **Raising the minimum size to be ready for peaks.** It pays for idle instances all day. When the question says cost-effective, look for scheduled scaling or a warm pool.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "route `/api` and `/images` to different services", "by host name" | ALB listener rules |
| "static IP address", "customers allow-list the address", "UDP", "millions of connections" | NLB |
| "third-party virtual firewall appliances inspect all traffic" | GWLB |
| "every weekday at 08:00", "a sale that starts on a known date" | Scheduled scaling |
| "scale based on the number of messages in the queue" | Target tracking on backlog per instance |
| "run a script before the instance is terminated" | Lifecycle hook |
| "instances take a long time to boot", "most cost-effective" | Warm pool |
| "users are logged out when the group scales in" | Session state in ElastiCache or DynamoDB |

## Read more

- [How Elastic Load Balancing works](https://docs.aws.amazon.com/elasticloadbalancing/latest/userguide/how-elastic-load-balancing-works.html)
- [Dynamic scaling for Amazon EC2 Auto Scaling](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-scale-based-on-demand.html)
- [Scaling policy based on Amazon SQS](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-using-sqs-queue.html)
- [Amazon EC2 Auto Scaling lifecycle hooks](https://docs.aws.amazon.com/autoscaling/ec2/userguide/lifecycle-hooks.html)
- [Warm pools for Amazon EC2 Auto Scaling](https://docs.aws.amazon.com/autoscaling/ec2/userguide/ec2-auto-scaling-warm-pools.html)
