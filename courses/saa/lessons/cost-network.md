---
id: cost-network
title: Network cost
domain: cost
competency: cost-network
order: 4
minutes: 14
---

## The idea

Compute and storage show up on the bill under their own names. Network cost hides in three kinds of line items:

1. **Data transfer** per gigabyte, which depends on where the bytes go.
2. **Hourly charges** for things that sit in the path: NAT gateways, interface endpoints, transit gateway attachments, VPN connections, Direct Connect ports, load balancers, public IPv4 addresses.
3. **Processing charges** per gigabyte through some of those same things.

The cheapest design keeps traffic on the shortest private path and puts as few metered devices in that path as possible.

## What data transfer costs

| Path | Charged? |
|---|---|
| Internet into AWS | Free |
| AWS out to the internet | Per GB. The largest transfer cost for most public workloads |
| Same Availability Zone, private IP addresses | Free |
| Same Availability Zone, public or Elastic IP addresses | Per GB in each direction |
| Between Availability Zones in one Region | Per GB in each direction |
| Between Regions | Per GB, charged for the data leaving the source Region |
| Amazon S3 or Amazon EC2 origin to Amazon CloudFront | Free |
| Amazon S3 to an AWS service in the same Region | Free |
| CloudFront out to viewers | Per GB, by edge location region |

What follows from the table:

- Instances that talk a lot should use **private IP addresses**. Inside one Availability Zone, tiers can exchange data for free. But high availability needs more than one zone, so the scenario has to say which matters more.
- Keep data and the compute that reads it in the **same Region**.
- Serve public content through **CloudFront**. The origin fetch is free, cached responses never reach the origin, and compression shrinks the bytes sent. A CloudFront **price class** limits the distribution to the cheaper edge regions. Viewers elsewhere are still served, from an edge location farther away.
- Every AWS-provided **public IPv4 address** is billed per hour, in use or idle, Elastic IP addresses included. Keep instances in private subnets behind a load balancer and release unused addresses.

## NAT gateways and VPC endpoints

A NAT gateway has an **hourly charge** and a **per-GB processing charge** for every byte through it, in both directions, on top of normal data transfer. A private subnet that downloads terabytes from Amazon S3 through a NAT gateway pays processing on all of it.

| Option | Cost | Fits |
|---|---|---|
| NAT gateway in each Availability Zone | An hourly charge per gateway | Production. One zone failing does not cut off the others, and no cross-zone transfer to reach the gateway |
| One shared NAT gateway | One hourly charge, plus cross-zone transfer from the other zones | Development and test, where losing internet access with that zone is acceptable |
| NAT instance | The EC2 instance only, no processing charge | Very small or non-critical traffic. You patch it, scale it and make it available yourself; bandwidth depends on the instance type |
| Gateway endpoint (S3, Amazon DynamoDB) | **No charge** | Always, when private subnets reach S3 or DynamoDB in the same Region |
| Interface endpoint (AWS PrivateLink) | Hourly per Availability Zone, plus per GB processed | Other AWS services, or S3 access from on premises, another Region or through a transit gateway |

A gateway endpoint is a route table entry. It works only from inside the VPC. For heavy traffic to other AWS services (Amazon ECR, Amazon CloudWatch, Amazon Kinesis), interface endpoints usually cost less than sending the same bytes through a NAT gateway.

## Hybrid and VPC-to-VPC links

| Option | You pay | Lead time and capacity |
|---|---|---|
| AWS Site-to-Site VPN | Per connection hour, plus data transfer out | Up in minutes over the existing internet link. Up to 1.25 Gbps per tunnel, performance varies |
| AWS Direct Connect | Port hours by capacity, plus data transfer out at a lower rate than internet egress | Weeks or longer to provision. Dedicated connections start at 1 Gbps; hosted connections from a partner come in smaller sizes |

Choose by volume and time. VPN fits low or occasional traffic, a deadline next week, or a backup path. Direct Connect fits large steady transfers, where the lower per-GB rate pays back the port charge, and workloads that need consistent latency. A VPN as the backup for one Direct Connect connection is cheaper than a second Direct Connect connection. Several branch offices can share one virtual private gateway (AWS VPN CloudHub), but each office still pays for its own VPN connection.

| Option | You pay | Fits |
|---|---|---|
| VPC peering | No charge for the connection, only data transfer (free inside one Availability Zone) | A few VPCs |
| AWS Transit Gateway | Per attachment hour, plus per GB processed | Many VPCs and on-premises links, where a mesh of peerings is unmanageable |

**AWS Global Accelerator** adds a fixed hourly fee per accelerator and a per-GB premium on top of normal data transfer. It improves latency and failover. It does not cache, so it never lowers egress.

## Requests and review

Amazon API Gateway bills per request and for data out. **Caching** (charged per hour by cache size, default TTL 300 seconds) answers repeated requests without invoking the backend. **Throttling** and usage plans cap how many requests a client can make, which protects the backend bill from a runaway client.

To review a workload, open AWS Cost Explorer grouped by usage type and look for data transfer, NAT gateway and endpoint lines. The AWS Cost and Usage Report gives the detail per resource, and VPC Flow Logs show which sources send the bytes.

## Exam traps

- **An interface endpoint for S3 from inside the VPC.** It works, but the gateway endpoint does the same for free.
- **A gateway endpoint for on-premises access to S3.** Gateway endpoints cannot be used over VPN, Direct Connect or from another Region. That case needs an interface endpoint.
- **One NAT gateway for a production workload in three zones.** Cheaper, but one zone failure removes internet access for all, and the other zones pay cross-zone transfer.
- **Direct Connect because it is "cheaper per GB".** The port is billed every hour and takes weeks to arrive. For small volumes or a deadline in days, VPN is the better choice.
- **Global Accelerator to reduce data transfer cost.** It adds a premium. CloudFront is the service that reduces origin egress.
- **Transit Gateway for two VPCs.** Peering has no hourly or processing charge.
- **Public IP addresses between instances in the same zone.** The traffic is charged. Private addresses are free.
- **A NAT instance "to save money" in production.** It saves the processing charge and gives you a single instance to operate.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "private subnets download large amounts from S3", "high NAT gateway charges" | Gateway endpoint for S3 |
| "reduce data transfer out for static content" | CloudFront in front of S3 |
| "users only in North America and Europe" with CloudFront | Price class |
| "needs connectivity within days" | Site-to-Site VPN |
| "large, steady data volumes, consistent throughput" | Direct Connect |
| "hundreds of VPCs" | Transit Gateway |
| "two VPCs, lowest cost" | VPC peering |
| "identical API responses requested repeatedly" | API Gateway caching |
| "high inter-AZ data transfer charges" | Keep components that talk a lot in one zone, use private IPs |

## Read more

- [Pricing for NAT gateways](https://docs.aws.amazon.com/vpc/latest/userguide/nat-gateway-pricing.html)
- [Gateway endpoints](https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html)
- [Understanding data transfer charges](https://docs.aws.amazon.com/cur/latest/userguide/cur-data-transfers-charges.html)
- [Compare NAT gateways and NAT instances](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-comparison.html)
- [What is VPC peering?](https://docs.aws.amazon.com/vpc/latest/peering/what-is-vpc-peering.html)
- [Cache settings for REST APIs in API Gateway](https://docs.aws.amazon.com/apigateway/latest/developerguide/api-gateway-caching.html)
