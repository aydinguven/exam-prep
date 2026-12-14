---
id: question-technique
title: Question technique
---

Every question has the same build: a scenario, a list of requirements hidden in it, and a last sentence that says what to optimise. Most wrong answers are sound designs that miss one requirement.

## Read the last sentence first

The last sentence tells you what the answer is measured by. Then read the scenario and underline every requirement.

| The question says | What decides |
|---|---|
| MOST cost-effective | The cheapest option that still meets every requirement. Not the cheapest overall. |
| LEAST operational overhead | Managed and serverless services win over anything you patch, scale or script yourself. |
| MOST secure | Least privilege, no long-lived credentials, private connectivity, encryption with keys you control where the scenario asks for control. |
| highest availability / MOST resilient | More than one Availability Zone at least; more than one Region only when the scenario asks for it. |
| LEAST amount of change / without changing the application | The answer must not need new code. Look for proxies, gateways and managed versions of the same engine or protocol. |
| as quickly as possible / fastest | Speed of delivery or migration decides, cost does not. |

## Requirements hide in single words

| Word in the scenario | What it rules in or out |
|---|---|
| in order, exactly once | A FIFO queue, not a standard queue |
| millions of requests, unpredictable spikes | Something that scales without capacity planning |
| within seconds / real time | Streaming, not batch |
| once a day, can be interrupted, can restart | Batch, and Spot capacity is acceptable |
| must not traverse the public internet | VPC endpoints, PrivateLink, Direct Connect |
| existing licences, physical cores | Dedicated Hosts |
| SMB, Windows, Active Directory | FSx for Windows File Server |
| POSIX, Linux, shared by many instances | Amazon EFS |
| cannot be deleted or changed for N years | Object Lock in compliance mode, or a vault lock |
| rarely accessed, immediate retrieval | An infrequent-access class, not an archive class with hours of retrieval |
| an RPO of minutes, an RTO of hours | These two numbers pick the disaster recovery strategy |

The lessons have a table like this for every topic, under "How the exam asks it".

## Eliminate, then choose

1. Strike every option that breaks a stated requirement. Usually two go at once.
2. Between the remaining two, apply the last sentence: which costs less, needs less work, or is more secure?
3. If both still seem right, reread the scenario for a number or a word you skipped. The difference is always in the text.

An option is not wrong because it is unfamiliar, and not right because it uses more services. The answer with the fewest moving parts that meets every requirement is usually the right one.

## Multiple-response questions

A question that asks for two or three answers says how many. You get the mark only when all of them are right. Treat each option as its own true-or-false statement against the scenario. The correct ones often form one solution together (one creates the thing, the other secures or connects it), but not always.

## Time

130 minutes for 65 questions is two minutes each. Long scenarios take three, short ones under one.

- Answer every question on the first pass, also when you are unsure, and flag it. An unanswered question is wrong. A guess between two is right half the time.
- Do not spend more than three minutes on the first pass.
- Use the time left for the flagged questions only. Change an answer when you find a requirement you missed, not because of doubt.
