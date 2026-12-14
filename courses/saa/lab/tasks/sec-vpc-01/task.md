---
id: sec-vpc-01
title: Security groups for three tiers
domain: secure
competency: sec-vpc
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Free: a VPC without gateways and security groups cost nothing. No instance is launched."
docs:
  - label: Security groups for your VPC
    url: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-groups.html
  - label: Security group rules
    url: https://docs.aws.amazon.com/vpc/latest/userguide/security-group-rules.html
---

## Task

Setup created the VPC `examprep-tiers` (10.20.0.0/16). A web application will run there in three tiers: load balancer, application servers, PostgreSQL database. Create three security groups in that VPC:

1. `examprep-web` lets in **HTTPS (TCP 443) from anywhere** on IPv4, and nothing else.
2. `examprep-app` lets in **TCP 8080 only from `examprep-web`**: from that security group, not from an address range.
3. `examprep-db` lets in **TCP 5432 only from `examprep-app`**.

Leave the outbound rules as they are.

## Hints

### Hint

In the VPC console, *Security groups*, *Create security group*. Choose the VPC `examprep-tiers` first: a security group belongs to one VPC.

### Hint

As the source of an inbound rule you can choose another security group instead of a CIDR block. Then only network interfaces that carry that group may connect, no matter what their addresses are.

## Checks

- examprep-web allows only HTTPS from anywhere
- examprep-app allows only port 8080 from examprep-web
- examprep-db allows only port 5432 from examprep-app

## Solution

```bash
VPC=$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=examprep-tiers --query 'Vpcs[0].VpcId' --output text)
WEB=$(aws ec2 create-security-group --vpc-id $VPC --group-name examprep-web --description "Load balancer" --query GroupId --output text)
APP=$(aws ec2 create-security-group --vpc-id $VPC --group-name examprep-app --description "Application servers" --query GroupId --output text)
DB=$(aws ec2 create-security-group --vpc-id $VPC --group-name examprep-db --description "Database" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id $WEB --protocol tcp --port 443 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id $APP --protocol tcp --port 8080 --source-group $WEB
aws ec2 authorize-security-group-ingress --group-id $DB --protocol tcp --port 5432 --source-group $APP
```

Why it works: security groups are stateful allow lists on network interfaces. Referencing a group instead of a CIDR block ties each tier to the one in front of it. When Auto Scaling adds an application server, it can reach the database as soon as it carries `examprep-app`, no matter what its address is. Nothing else in the VPC can. Because they are stateful, the return traffic of an allowed connection is let out without an outbound rule for it. Network ACLs are the stateless layer, at the subnet level. They can deny traffic. Security groups cannot.
