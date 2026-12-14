---
id: perf-database-01
title: A sessions table that scales and recovers
domain: performing
competency: perf-database
host: aws
minutes: 15
difficulty: 2
kind: build
cost: "Practically free: an empty on-demand table costs nothing, and point-in-time recovery is billed by the size of the table, which stays empty. Do not load data into it."
docs:
  - label: DynamoDB on-demand capacity mode
    url: https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/on-demand-capacity-mode.html
  - label: Point-in-time recovery for DynamoDB
    url: https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/Point-in-time-recovery.html
  - label: Time to Live (TTL) in DynamoDB
    url: https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/TTL.html
---

## Task

The table `examprep-sessions` stores web sessions. Traffic is spiky and hard to predict, sessions are worthless after they expire, and last month somebody deleted the table by mistake. Setup created the table with provisioned capacity and nothing else. Change the table so that:

1. The table uses **on-demand** capacity, so it follows the spikes without capacity planning.
2. **Point-in-time recovery** is on.
3. **Time to Live** deletes items by the attribute **`expiresAt`**.
4. **Deletion protection** is on.

## Hints

### Hint

In the DynamoDB console, open the table. Capacity mode is under *Additional settings*, *Read/write capacity*. Point-in-time recovery is under *Backups*, and deletion protection under *Additional settings*. TTL is under *Additional settings*, *Time to Live*.

### Hint

With the CLI: `update-table --billing-mode PAY_PER_REQUEST`, `update-continuous-backups`, `update-time-to-live` and `update-table --deletion-protection-enabled`. A table accepts one `update-table` change at a time while it is updating, so wait until it is `ACTIVE` again between them.

## Checks

- examprep-sessions uses on-demand capacity
- Point-in-time recovery is on
- TTL deletes items by expiresAt
- Deletion protection is on

## Solution

```bash
aws dynamodb update-table --table-name examprep-sessions --billing-mode PAY_PER_REQUEST
aws dynamodb wait table-exists --table-name examprep-sessions
aws dynamodb update-continuous-backups --table-name examprep-sessions --point-in-time-recovery-specification PointInTimeRecoveryEnabled=true
aws dynamodb update-time-to-live --table-name examprep-sessions --time-to-live-specification Enabled=true,AttributeName=expiresAt
aws dynamodb update-table --table-name examprep-sessions --deletion-protection-enabled
```

Why it works: on-demand capacity bills per request and handles sudden peaks, which suits spiky or unknown traffic. Provisioned capacity with auto scaling is cheaper for steady, predictable load. Point-in-time recovery lets you restore the table to any second of the recovery period into a new table, which covers bad writes and deletes. TTL deletes expired items in the background at no cost, with no write capacity used; the attribute holds an expiry time in Unix epoch seconds. Deletion protection makes `DeleteTable` fail until someone turns it off, a deliberate second step.
