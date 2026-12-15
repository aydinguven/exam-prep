---
id: sec-vpc
title: VPC security design
domain: secure
competency: sec-vpc
order: 3
minutes: 16
---

## The idea

A virtual private cloud (VPC) is your own network inside AWS. Nothing in it reaches the internet or is reachable from it until a route and a rule allow it. For every tier of an application, VPC security decides three things:

- Which **route** its subnet has.
- Which **firewall rules** apply.
- How it reaches **AWS services and other networks** without going over the internet.

This lesson covers the security side. Throughput and price of NAT gateways, endpoints and hybrid links are in the performance and cost lessons.

## Subnets, routes and gateways

A subnet is public or private only because of its route table. There is no "public" setting on the subnet itself.

| Piece | What it does | Security meaning |
|---|---|---|
| Internet gateway | Attached to the VPC; two-way internet access for resources with a public IPv4 address | A subnet whose route table sends `0.0.0.0/0` to it is a **public subnet** |
| NAT gateway | Lives in a public subnet; lets private resources start connections to the internet | Outbound only. Nothing on the internet can start a connection through it |
| Route table | One per subnet (or the main route table by default) | A subnet with no route to an internet gateway is a **private subnet** |

In the standard three-tier layout, the load balancer is in public subnets and accepts 443 from the internet. The application tier is in private subnets and accepts traffic only from the load balancer's security group. The database tier is in private subnets and accepts only the database port from the application tier's security group. Only the load balancer, the NAT gateway and a bastion host (if you still use one) belong in public subnets. For IPv6, the outbound-only equivalent of a NAT gateway is an egress-only internet gateway.

## Security groups and network ACLs

| | Security group | Network ACL |
|---|---|---|
| Attached to | Network interface (instance, load balancer, RDS, interface endpoint) | Subnet |
| State | **Stateful**: return traffic is allowed automatically | **Stateless**: return traffic needs its own rule |
| Rules | Allow only | Allow and **deny** |
| Evaluation | All rules are considered together | In order, lowest rule number first; first match wins |
| Source can be | CIDR, prefix list, or **another security group** | CIDR only |
| Default | New group: no inbound, all outbound | Default ACL allows everything; a custom ACL denies everything until you add rules |

Decisions that follow from the table:

- **Block a specific IP address or range**: network ACL deny rule (or AWS WAF for HTTP). A security group cannot deny.
- **Allow only the application tier to reach the database**: database security group with the application security group as the source. This keeps working when Auto Scaling replaces instances, because it does not depend on IP addresses.
- **Traffic works one way but replies are lost** after someone edited a network ACL: the outbound rule for ephemeral ports (1024 to 65535) is missing.

## Administrative access without open ports

| | Bastion host | Systems Manager Session Manager |
|---|---|---|
| Where | EC2 instance in a public subnet | No extra instance |
| Inbound ports | SSH 22 or RDP 3389 open to some source range | **None** |
| Credentials | SSH key pairs to distribute and rotate | IAM policies decide who can start a session |
| Audit | You build it | Session starts in AWS CloudTrail; output can go to Amazon S3 or Amazon CloudWatch Logs |
| You need | Patching and hardening of the bastion | SSM Agent, an instance profile with Systems Manager permissions, and a path to the Systems Manager endpoints (NAT gateway or interface endpoints) |

"No inbound ports", "no SSH keys" and "audited access" all point to AWS Systems Manager Session Manager.

Systems Manager does more than sessions. Run Command and Patch Manager need the same three things on the instance (SSM Agent, instance profile, a path to the endpoints). Systems Manager also manages on-premises servers and virtual machines.

| Tool | What it does |
|---|---|
| Run Command | Runs a command or script on many instances at once, with nobody logging in |
| Patch Manager | Scans and patches operating systems at scale |
| Automation | Runs runbooks of administrative steps, for example to fix a resource that an AWS Config rule reports |
| Parameter Store | Stores configuration values and secrets (next lesson) |

## Reaching AWS services privately

By default, an instance reaches Amazon S3 or Amazon DynamoDB through their public endpoints, which requires a NAT gateway or a public IP address. VPC endpoints remove that need.

| | Gateway endpoint | Interface endpoint (AWS PrivateLink) |
|---|---|---|
| Services | **Amazon S3 and DynamoDB only** | Most AWS services, including S3 and DynamoDB, plus your own or partner services |
| How it works | A target in the subnet's route table (a prefix list) | A network interface with a private IP address in your subnet |
| Protected by | Endpoint policy | Endpoint policy **and security groups** |
| Usable from on-premises or another Region | No, only from inside the VPC | Yes, over AWS Direct Connect, VPN, peering or a transit gateway |

An **endpoint policy** limits what can be done *through the endpoint* (for example only one bucket). It does not grant anything by itself. IAM and bucket policies must still allow the request. The opposite is also possible: a bucket that accepts requests only through your endpoint. For that, write a bucket policy that denies every request where the `aws:sourceVpce` condition key is not your endpoint ID.

PrivateLink also publishes *your* service (behind a Network Load Balancer) to other VPCs and accounts without peering. The consumer gets one endpoint, not a route into your VPC.

## Seeing and filtering traffic

| Tool | What it sees | Use it for |
|---|---|---|
| VPC Flow Logs | Metadata of IP traffic (addresses, ports, protocol, ACCEPT or REJECT) for a VPC, subnet or network interface. **No packet contents** | Find why a connection is rejected, audit who talked to whom. Delivered to CloudWatch Logs, S3 or Amazon Data Firehose |
| AWS Network Firewall | Traffic entering or leaving the VPC; managed stateful firewall with intrusion prevention | Filter outbound traffic by **domain name**, run Suricata-compatible rules |

Security groups and network ACLs filter on addresses and ports only. "Allow outbound HTTPS only to approved domains" needs Network Firewall.

## Hybrid connections

| Link | Path | Encrypted? |
|---|---|---|
| AWS Site-to-Site VPN | Internet | Yes, IPsec. Two tunnels per connection |
| AWS Direct Connect | Private dedicated line | **No, not by default** |
| Site-to-Site VPN over Direct Connect | Private line | Yes, IPsec end to end |
| Direct Connect with MACsec | Private line | Yes, layer 2 encryption between your device and the Direct Connect location; dedicated connections that support it, not hosted connections |

"Private" and "encrypted" are different requirements. Direct Connect alone meets only the first.

Site-to-Site VPN joins a whole network to the VPC through a router. **AWS Client VPN** joins single users: remote employees run an OpenVPN-based client on their laptops and reach the VPC, and through it the on-premises network. Users sign in with Active Directory, SAML single sign-on or certificates.

## Exam traps

- **"Add a deny rule to the security group."** Security groups have no deny rules. Use a network ACL.
- **A NAT gateway in a private subnet.** It must sit in a public subnet that has a route to the internet gateway. The private subnet's route table then points to the NAT gateway.
- **A gateway endpoint for on-premises access to S3 over Direct Connect.** Gateway endpoints work only for traffic that starts inside the VPC. Use an interface endpoint.
- **Flow logs to read payloads or to block traffic.** They record metadata and block nothing.
- **Direct Connect chosen because the data must be encrypted.** It is not encrypted on its own.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "block specific IP addresses" for a subnet | Network ACL deny rule |
| "only the application tier may connect to the database" | Security group that references a security group |
| "access S3 without traversing the internet", no extra cost | Gateway endpoint |
| "access S3 privately from on-premises" | Interface endpoint over Direct Connect or VPN |
| "no inbound ports, no SSH keys, audited" | Session Manager |
| "filter outbound traffic by domain name" | AWS Network Firewall |
| "encrypted, and must not use the internet" | VPN over Direct Connect, or MACsec |
| "remote employees connect from their laptops" | AWS Client VPN |
| "run a script on" or "patch" a fleet of instances, no SSH | Systems Manager Run Command, Patch Manager |

## Read more

- [Security groups](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-groups.html)
- [Network ACLs](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html)
- [Gateway endpoints](https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html)
- [Logging IP traffic using VPC Flow Logs](https://docs.aws.amazon.com/vpc/latest/userguide/flow-logs.html)
- [AWS Systems Manager Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html)
- [Encryption in AWS Direct Connect](https://docs.aws.amazon.com/directconnect/latest/UserGuide/encryption-in-transit.html)
