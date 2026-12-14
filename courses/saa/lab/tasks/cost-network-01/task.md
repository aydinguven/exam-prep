---
id: cost-network-01
title: Reach S3 from private subnets without a NAT gateway
domain: cost
competency: cost-network
host: aws
minutes: 10
difficulty: 1
kind: build
cost: "Free: gateway endpoints for S3 have no hourly or data charge, and the VPC has no gateways. Do not create an interface endpoint here: those cost money for every hour."
docs:
  - label: Gateway endpoints for Amazon S3
    url: https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints-s3.html
  - label: Control access to VPC endpoints using endpoint policies
    url: https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints-access.html
---

## Task

Batch jobs in the private subnets of the VPC `examprep-private` copy terabytes to and from S3 every night. Today that traffic would go through a NAT gateway, which charges for every gigabyte. Setup created the VPC with two private subnets that share the route table `examprep-private-rt`. Send their S3 traffic through a gateway endpoint instead, so that:

1. The VPC has a **gateway endpoint for Amazon S3**.
2. The endpoint is attached to the route table **`examprep-private-rt`**, so the private subnets use it.
3. The **endpoint policy** allows S3 actions only on buckets whose names start with `examprep-{{account}}-`, so the endpoint cannot be used to copy data to anyone else's bucket.

## Hints

### Hint

VPC console, *Endpoints*, *Create endpoint*: choose *AWS services*, the service `com.amazonaws.{{region}}.s3` of type **Gateway**, the VPC, and the route table.

### Hint

An endpoint policy is a resource policy with a principal. List both the bucket ARNs and the object ARNs: `arn:aws:s3:::examprep-{{account}}-*` and `arn:aws:s3:::examprep-{{account}}-*/*`.

## Checks

- The VPC has a gateway endpoint for S3
- The endpoint is attached to examprep-private-rt
- The endpoint policy allows only the examprep buckets of this account

## Solution

`endpoint-policy.json`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::examprep-{{account}}-*", "arn:aws:s3:::examprep-{{account}}-*/*"]
    }
  ]
}
```

```bash
VPC=$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=examprep-private --query 'Vpcs[0].VpcId' --output text)
RT=$(aws ec2 describe-route-tables --filters Name=tag:Name,Values=examprep-private-rt --query 'RouteTables[0].RouteTableId' --output text)
aws ec2 create-vpc-endpoint --vpc-id $VPC --vpc-endpoint-type Gateway --service-name com.amazonaws.{{region}}.s3 --route-table-ids $RT --policy-document file://endpoint-policy.json
```

Why it works: a gateway endpoint adds a route to the route table, with the S3 prefix list as the destination. Traffic to S3 in the same Region then leaves the subnet through the endpoint instead of the NAT gateway. Gateway endpoints (S3 and DynamoDB only) cost nothing; interface endpoints cost per hour and per gigabyte but also work from on premises and from other Regions. The endpoint policy is a second filter, on top of the callers' IAM permissions. Here it stops data from leaving through the endpoint to buckets outside your own naming scheme.
