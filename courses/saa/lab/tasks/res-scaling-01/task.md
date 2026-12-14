---
id: res-scaling-01
title: An Auto Scaling group across two Availability Zones
domain: resilient
competency: res-scaling
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Free while the group has 0 instances, as this task asks. Each instance you let it start costs money per second it runs, so keep desired capacity at 0."
docs:
  - label: Create an Auto Scaling group using a launch template
    url: https://docs.aws.amazon.com/autoscaling/ec2/userguide/create-asg-launch-template.html
  - label: Target tracking scaling policies
    url: https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-scaling-target-tracking.html
---

## Task

Setup created the VPC `examprep-web` with the subnets `examprep-web-a` and `examprep-web-b` in two Availability Zones, and the launch template `examprep-web` (Amazon Linux 2023, t3.micro). Build the Auto Scaling group that will run the web tier:

1. The group `examprep-web-asg` launches from the template `examprep-web` (the latest version) into **both subnets**, so it survives the loss of one Availability Zone.
2. It has **minimum 0, maximum 4, desired 0** instances. Zero keeps this exercise free; a real web tier would have a minimum of 2.
3. A **target tracking** policy keeps the group's **average CPU utilization at 50%**.

## Hints

### Hint

EC2 console, *Auto Scaling groups*, *Create Auto Scaling group*. Choose the launch template, then the VPC `examprep-web` and both subnets. Skip the load balancer. On the group size page, set 0, 0 and 4 and choose *Target tracking scaling policy*.

### Hint

With the CLI, the subnets go in `--vpc-zone-identifier` as one comma-separated string; the policy is `aws autoscaling put-scaling-policy --policy-type TargetTrackingScaling` with the predefined metric `ASGAverageCPUUtilization`.

## Checks

- examprep-web-asg uses examprep-web in two Availability Zones
- The group has minimum 0, maximum 4 and desired 0
- A target tracking policy keeps average CPU at 50%

## Solution

```bash
A=$(aws ec2 describe-subnets --filters Name=tag:Name,Values=examprep-web-a --query 'Subnets[0].SubnetId' --output text)
B=$(aws ec2 describe-subnets --filters Name=tag:Name,Values=examprep-web-b --query 'Subnets[0].SubnetId' --output text)
aws autoscaling create-auto-scaling-group --auto-scaling-group-name examprep-web-asg \
  --launch-template 'LaunchTemplateName=examprep-web,Version=$Latest' \
  --min-size 0 --max-size 4 --desired-capacity 0 --vpc-zone-identifier "$A,$B"
aws autoscaling put-scaling-policy --auto-scaling-group-name examprep-web-asg --policy-name cpu50 \
  --policy-type TargetTrackingScaling \
  --target-tracking-configuration '{"PredefinedMetricSpecification":{"PredefinedMetricType":"ASGAverageCPUUtilization"},"TargetValue":50}'
```

Why it works: the group spreads instances evenly over the subnets it is given. When one zone fails, it replaces the instances in a healthy zone. That is why a highly available tier always gets subnets in at least two Availability Zones. A launch template holds everything about the instance (AMI, type, security groups, user data) and is versioned, so the group can roll forward to a new version. Target tracking works like a thermostat. Auto Scaling creates the CloudWatch alarms itself. It adds or removes instances to keep the metric near the target, within the minimum and maximum.
