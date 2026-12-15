---
id: perf-network
title: High-performing and scalable networks
domain: performing
competency: perf-network
order: 4
minutes: 17
---

## The idea

Network performance depends on how far traffic travels, over which network, and through how many bottlenecks. AWS gives you three ways to improve it:

- Bring the content or the entry point close to the user (edge services, more Regions, Local Zones).
- Keep traffic on the AWS backbone or a private line and off the public internet.
- Connect networks with the simplest topology that meets the requirement, with address ranges planned for growth.

Know for each service what it carries (HTTP only, or any TCP and UDP) and what it cannot do.

## Edge: CloudFront, Global Accelerator, Transfer Acceleration

| | Amazon CloudFront | AWS Global Accelerator |
|---|---|---|
| Carries | HTTP, HTTPS, WebSocket | Any TCP or UDP |
| How it speeds things up | Caches content at edge locations | No caching. Traffic enters the AWS network at the nearest edge location and stays on the backbone |
| What clients connect to | A DNS name, with changing IP addresses | Two static anycast IPv4 addresses |
| Targets | Origins: Amazon S3 buckets, load balancers, any HTTP server | Endpoints: Application Load Balancers, Network Load Balancers, EC2 instances, Elastic IP addresses, in one or more Regions |
| Failover | Origin group: a primary and a secondary origin, for GET, HEAD and OPTIONS requests | Health checks move traffic to a healthy endpoint or Region, with no dependence on DNS caching |
| Choose it for | Websites, APIs, video | Games, VoIP, non-HTTP protocols, fixed IP addresses for allow lists, fast Regional failover |

One distribution can have several origins. **Cache behaviours** send each path pattern (`/api/*`, `/images/*`) to an origin, with its own caching rules. This way, static files from S3 and dynamic requests from a load balancer share one domain. For private content, use a **signed URL** for one file or for clients that do not support cookies. Use **signed cookies** for many files, without changing the URLs.

Code at the edge:

| | CloudFront Functions | Lambda@Edge |
|---|---|---|
| Runs on | Viewer request, viewer response | Viewer and origin request and response |
| Can do | Header changes, URL rewrites and redirects, cache key normalisation | Calls to any network destination, access to the request body, third-party libraries, heavier processing |
| Scale and cost | Millions of requests per second, sub-millisecond, cheaper | Lower throughput, higher latency and price |

**S3 Transfer Acceleration** speeds up long-distance **transfers to and from one bucket**: data enters at the nearest edge location and continues over the AWS network. It does not cache and does not replicate. Combine it with multipart upload.

**Placement.** You can also move the compute closer to the users:

- A Region close to the users.
- Several Regions, with Amazon Route 53 **latency routing** between them. It picks by network latency, not by distance.
- An AWS Local Zone, for very low latency in one city.

## Hybrid links: Site-to-Site VPN and Direct Connect

| | AWS Site-to-Site VPN | AWS Direct Connect |
|---|---|---|
| Path | Encrypted IPsec tunnels over the internet | Private physical link through a Direct Connect location, never on the internet |
| Time to set up | Minutes to hours | Weeks or longer |
| Bandwidth | Up to 1.25 Gbps per standard tunnel, two tunnels per connection | Dedicated: 1, 10, 100 or 400 Gbps. Hosted (from a partner): 50 Mbps up to 25 Gbps |
| Performance | Varies with the internet | Consistent |
| Encryption | Always | Not by default. Run a VPN over it, or use MACsec where supported |

A **dedicated connection** is a physical port for one customer, requested from AWS. A **hosted connection** is provisioned by an AWS Direct Connect Partner.

A **Direct Connect gateway** is a global object: through it one connection reaches VPCs in many Regions. A public virtual interface reaches AWS public endpoints such as S3, not private addresses in a VPC.

One Direct Connect connection is a single point of failure. The strongest design is a second connection at a second location. The cheapest is a Site-to-Site VPN as backup, with lower bandwidth during failover.

**More bandwidth.** On a transit gateway, equal-cost multi-path (ECMP) routing spreads traffic over several VPN tunnels and adds their bandwidth together. It needs dynamic (BGP) routing. For Direct Connect, a link aggregation group (LAG) joins several dedicated connections of the same speed at one location into one logical connection.

## Connecting VPCs: peering, Transit Gateway, PrivateLink

| | VPC peering | AWS Transit Gateway | AWS PrivateLink |
|---|---|---|---|
| Shape | One to one | Hub and spoke | One service to many consumers |
| Gives access to | The whole peer VPC | Every attached network, controlled by transit gateway route tables | One service behind a Network Load Balancer, through an interface endpoint in the consumer VPC |
| Transitive | No. A to B and B to C does not give A to C | Yes | Not applicable |
| Overlapping CIDR blocks | Not allowed | Cannot be routed | Fine |
| On-premises attachment | None, and a peer's VPN or Direct Connect cannot be used through the peering | VPN and Direct Connect gateway attach to the hub | None |
| Choose it for | A few VPCs, also across accounts and Regions | Many VPCs and hybrid networks. Regional, with inter-Region peering between transit gateways | Exposing one application to other VPCs or customers without opening the network |

## Private and hybrid DNS

Amazon Route 53 keeps DNS records in hosted zones. A **public hosted zone** answers queries from the internet. A **private hosted zone** answers only inside the VPCs you associate with it, which can be VPCs in other accounts, so a name such as `db.corp.internal` resolves to a private address. The VPC needs `enableDnsSupport` and `enableDnsHostnames` set to true. One domain name can have a public and a private zone with different answers (split-view DNS).

Every VPC has a built-in DNS resolver, Route 53 Resolver (current documentation says Route 53 VPC Resolver). In a hybrid network, names must resolve in both directions:

| Direction | Resolver endpoint | Example |
|---|---|---|
| On premises asks for names in AWS | **Inbound endpoint**: on-premises DNS servers forward queries to it | A server in the data centre resolves a record in a private hosted zone |
| AWS asks for names on premises | **Outbound endpoint**, with forwarding rules for chosen domains | An EC2 instance resolves `corp.example.com` through the company's DNS servers |

Both directions travel over the VPN or Direct Connect link. Forwarding rules can be shared with other accounts through AWS RAM.

## Addresses and load balancers

**CIDR planning.** A VPC IPv4 block is between /16 and /28. You cannot change a block, only add secondary ones. A subnet cannot be resized. AWS reserves five addresses in every subnet (a /24 gives 251, a /28 gives 11). Each subnet is in one Availability Zone. Choose ranges that do not overlap with other VPCs or the on-premises network, or peering, Transit Gateway and VPN routing will not work later. Leave room for load balancers and endpoints, which also consume subnet addresses.

**IPv6.** A VPC can be dual-stack. IPv6 addresses are globally unique and therefore public. Outbound-only IPv6 access uses an **egress-only internet gateway**: instances can open connections to the internet, and the internet cannot open connections to them. It is the IPv6 counterpart of a NAT gateway.

| | Application Load Balancer (ALB) | Network Load Balancer (NLB) |
|---|---|---|
| Layer | 7: HTTP, HTTPS, gRPC, WebSocket | 4: TCP, UDP, TLS |
| Routing | Host, path, header, query string | By connection (flow) |
| Performance | Scales with load | Millions of requests per second, very low latency |
| Addresses | DNS name, changing IP addresses | One static IP address per Availability Zone, optionally an Elastic IP address |

Fixed IP addresses with layer 7 routing: an NLB with the ALB as its target, or Global Accelerator in front.

## Exam traps

- **CloudFront for UDP or a custom TCP protocol.** CloudFront is HTTP only. Use Global Accelerator.
- **Routing through a peered VPC** to a third VPC or its NAT gateway. Peering is not transitive.
- **Direct Connect when connectivity is needed this week, or as encrypted.** It takes weeks and is private, not encrypted.
- **Peering or Transit Gateway when address ranges overlap.** Use PrivateLink.
- **NAT gateway for outbound-only IPv6.** Use an egress-only internet gateway.
- **ALB when the client needs a fixed IP address.** An ALB has none.
- **An inbound endpoint so that EC2 instances can resolve on-premises names.** Read the direction from the VPC's side. Queries that leave the VPC use the outbound endpoint.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "static IP addresses", "UDP", "fail over between Regions in seconds" | Global Accelerator |
| "static and dynamic content under one domain", "cache" | CloudFront with several origins and cache behaviours |
| "users worldwide upload large files to one bucket" | S3 Transfer Acceleration |
| "consistent network performance", "must not traverse the internet" | Direct Connect |
| "one Direct Connect, VPCs in several Regions" | Direct Connect gateway |
| "hundreds of VPCs", "central hub", "transitive" | Transit Gateway |
| "expose a single service", "overlapping CIDR", "SaaS provider" | PrivateLink |
| "IPv6 instances must reach the internet but not be reachable" | Egress-only internet gateway |
| "millions of connections", "TCP or UDP", "static IP per AZ" | Network Load Balancer |
| "on-premises servers must resolve private hosted zone names" | Route 53 Resolver inbound endpoint |
| "instances must resolve on-premises domain names" | Route 53 Resolver outbound endpoint with a forwarding rule |
| "more VPN bandwidth than one tunnel gives" | Several tunnels with ECMP on a transit gateway |

## Read more

- [Optimize high availability with CloudFront origin failover](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/high_availability_origin_failover.html)
- [Choose between CloudFront Functions and Lambda@Edge](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/edge-functions-choosing.html)
- [What is AWS Global Accelerator?](https://docs.aws.amazon.com/global-accelerator/latest/dg/what-is-global-accelerator.html)
- [Direct Connect gateways](https://docs.aws.amazon.com/directconnect/latest/UserGuide/direct-connect-gateways-intro.html)
- [VPC peering basics](https://docs.aws.amazon.com/vpc/latest/peering/vpc-peering-basics.html)
- [What is AWS Transit Gateway?](https://docs.aws.amazon.com/vpc/latest/tgw/what-is-transit-gateway.html)
