---
id: gen-aws
title: "AWS services for GenAI: Bedrock, Nova, JumpStart, AgentCore, Strands Agents, Quick, Kiro; cost tradeoffs"
domain: gen
competency: gen-aws
order: 4
minutes: 11
---

## The idea

AWS offers GenAI at three levels. Pick the highest level that meets the need: the higher the level, the less you build and operate.

| Level | You get | Services |
|---|---|---|
| Ready-made applications | A finished AI tool for business users or developers, no model to manage | Amazon Quick, Kiro, AWS Transform |
| Managed model and agent platform | Foundation models (FMs) through an API, plus building blocks for RAG, agents and safety | Amazon Bedrock, Amazon Bedrock AgentCore, Amazon Nova, Strands Agents |
| Your own model hosting | Full control of the model, the instances and the endpoint | Amazon SageMaker AI, SageMaker JumpStart |

## Amazon Bedrock and Amazon Nova

**Amazon Bedrock** is a fully managed service that gives access to FMs from many providers (Amazon, Anthropic, Meta, Mistral AI, OpenAI and others) with no infrastructure to manage. Its Converse API works the same across models, so switching models needs no rewrite. Model providers have no access to your prompts and completions.

Features to know by name (detail in later lessons):

| Feature | Purpose |
|---|---|
| Knowledge Bases | Managed RAG over your documents |
| Guardrails | Filter harmful content, block topics, redact PII, check grounding |
| Model customization | Fine-tuning, reinforcement fine-tuning, distillation |
| Evaluations | Compare models and knowledge bases with metrics, a judge model or human reviewers |
| Prompt Management | Save, version and test prompts |

**Amazon Bedrock Agents** is now **Amazon Bedrock Agents Classic**, closed to new customers since July 30, 2026; new agents go to AgentCore.

**Amazon Nova** is Amazon's own family of FMs, used through Bedrock. The current generation, Amazon Nova 2, includes Nova 2 Lite (text, images, video and documents in, text out), Nova 2 Sonic (speech-to-speech conversation) and Nova Multimodal Embeddings (vectors for search). Nova Canvas (images) and Nova Reel (video), common in older study material, reached end of life on Amazon Bedrock on September 30, 2026.

## SageMaker AI and SageMaker JumpStart

**Amazon SageMaker AI** (Amazon SageMaker until December 2024) builds, trains and deploys ML models and FMs on infrastructure you size and control. **SageMaker JumpStart** is its model hub: pretrained, mostly open-source models to fine-tune, evaluate and deploy to **your own endpoint**.

| Choose | When |
|---|---|
| Bedrock | You want an FM through an API, pay per token, no servers, fastest start |
| JumpStart or SageMaker AI | A specific open model Bedrock lacks, full control of instances, or your own training code |

A SageMaker AI endpoint bills for every hour it runs, busy or idle. Bedrock on-demand bills only for the tokens you use.

## Agents: AgentCore and Strands Agents

**Amazon Bedrock AgentCore** deploys and operates agents built with any framework (Strands Agents, LangGraph, CrewAI, others) and any model, with no infrastructure to manage. Its services work together or alone:

| Service | Does |
|---|---|
| Runtime | Serverless hosting; each session runs in its own isolated microVM |
| Memory | Short-term and long-term memory |
| Gateway | Turns APIs and AWS Lambda functions into MCP tools; one secure entry point to tools |
| Identity | Agent identity and credentials, with existing identity providers |
| Policy | Deterministic rules checked on every tool call through Gateway |
| Observability | Traces of each step, in Amazon CloudWatch |
| Code Interpreter, Browser | Sandboxed code execution, a cloud browser for web tasks |

**Strands Agents** is an open-source SDK for writing agents in code (Python, TypeScript, Rust), with tools, MCP, memory and multi-agent patterns. Amazon Bedrock is its default model provider; its agents run on AgentCore Runtime, AWS Lambda, containers or Amazon EC2.

## Ready-made AI applications

| Service | For whom | What it does |
|---|---|---|
| Amazon Quick | Business users | An AI workspace: chat with agents over company data, Quick Sight dashboards, Quick Flows and Quick Automate for automation, Quick Research for cited reports, apps from a description |
| Kiro | Developers | An AI coding agent with spec-driven development (requirements, design, tasks), steering files, hooks and MCP; IDE, CLI, web and mobile |
| AWS Transform | Migration teams | Agentic AI that migrates and modernizes mainframe, VMware and other server workloads and .NET applications |

Names to untangle: the current user guide says **AWS Quick**; it evolved from **Amazon QuickSight**, now its Quick Sight feature. **Amazon Q Business** is closed to new customers, and AWS points to Quick. **Amazon Q Developer** IDE plugins reach end of support on April 30, 2027, and AWS points to Kiro.

## Why managed GenAI services

Lower barrier to entry (no ML team, no GPUs to buy), speed to market (an API call instead of a training project), pay-as-you-go cost, security and compliance (IAM, encryption, AWS PrivateLink, AWS CloudTrail logging; Bedrock is in scope for SOC and ISO and is HIPAA eligible) and safety features such as Guardrails. AWS secures the infrastructure; you control your data, access and configuration.

## Cost tradeoffs

| Option | How you pay | Fits |
|---|---|---|
| On-demand (Standard tier) | Per input and output token | Variable or unpredictable traffic |
| Batch inference | Prompts in files in Amazon S3, results written to S3 later; 50% lower price for supported models | Large jobs that need no immediate answer |
| Flex tier | Discounted price for longer processing times | Evaluations, summarization, agent work that can wait |
| Priority tier | Premium price, fastest response | Customer-facing, latency-sensitive traffic |
| Provisioned Throughput | Hourly per model unit; no commitment, 1 month or 6 months (longer is cheaper per hour) | Steady high volume; most custom models need it |
| Cross-Region inference | No extra routing charge; geographic profiles stay in one geography (US, EU, APAC), global profiles route worldwide for about 10% lower price | More throughput and resilience; data residency decides geographic or global |

Also weigh: a **custom model** adds training cost (tokens times epochs), monthly storage and usually Provisioned Throughput; models and prices differ by **Region**; smaller models and shorter prompts cut cost and latency.

## Exam traps

- **SageMaker AI endpoints for "no infrastructure to manage".** That is Bedrock.
- **Provisioned Throughput for spiky or low traffic.** You pay every hour; on-demand is cheaper.
- **Batch inference for a chatbot.** Batch is asynchronous through S3.
- **Global cross-Region inference with a data residency rule.** Use a geographic profile.
- **Amazon Q Business or Bedrock Agents for a new project.** Both are closed to new customers; use Quick or AgentCore.
- **Kiro for business dashboards.** Kiro is for developers; Quick is for business users.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "access FMs from several providers through one API", "no infrastructure" | Amazon Bedrock |
| "deploy an open-source model to our own endpoint", "control the instances" | SageMaker JumpStart |
| "deploy and operate agents securely at scale, any framework" | Amazon Bedrock AgentCore |
| "open-source SDK to build agents in code" | Strands Agents |
| "business users ask questions over company data and automate tasks" | Amazon Quick |
| "spec-driven development", "AI coding agent" | Kiro |
| "modernize mainframe or VMware workloads" | AWS Transform |
| "thousands of documents overnight at the lowest cost" | Batch inference |
| "steady high volume", "custom model" | Provisioned Throughput |

## Read more

- [Amazon Bedrock overview](https://docs.aws.amazon.com/bedrock/latest/userguide/what-is-bedrock.html)
- [What is Amazon Bedrock AgentCore?](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/what-is-bedrock-agentcore.html)
- [SageMaker JumpStart pretrained models](https://docs.aws.amazon.com/sagemaker/latest/dg/studio-jumpstart.html)
- [What is AWS Quick?](https://docs.aws.amazon.com/quick/latest/userguide/what-is.html)
- [Service tiers for optimizing performance and cost](https://docs.aws.amazon.com/bedrock/latest/userguide/service-tiers-inference.html)
- [Route model inference requests across AWS Regions with cross-Region inference](https://docs.aws.amazon.com/bedrock/latest/userguide/cross-region-inference.html)
