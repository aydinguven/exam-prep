---
id: gen-agents
title: "Agentic AI: agents, tools, memory, MCP and multi-agent patterns"
domain: gen
competency: gen-agents
order: 2
minutes: 10
---

## The idea

A chatbot answers. An **AI agent** gets something done. It uses a foundation model (FM) to plan toward a goal, calls tools (APIs, databases, other services), observes the results, and decides the next step, in a loop, until the goal is met or it needs a person.

An agent is an FM plus four things: **instructions** (its role and rules), **tools** it may call, **memory** of what happened, and the **loop** (often called the harness) that runs plan, act, observe, repeat.

| | Chatbot | Fixed workflow | Agent |
|---|---|---|---|
| Who decides the next step | No next step: one reply per message | The developer, in code, in advance | The model, at run time |
| Fits | Questions and answers, drafting | A known, repeated sequence that must be predictable and auditable | Multi-step tasks where the path depends on what the agent finds |
| Cost and risk | Low | Low, predictable | Higher: more model calls, possible loops or wrong actions |

If the steps never change, a workflow is cheaper and easier to audit.

## Tools and memory

A **tool** has a name, a description and an input schema. The model reads the descriptions, picks a tool and fills in the parameters. The model does not run the tool: your application (or a managed service such as Amazon Bedrock in server-side mode) executes it and returns the result into the context.

| Memory | Scope | Example |
|---|---|---|
| Short-term | Turn by turn inside one session | "What about tomorrow?" is understood as the weather in Seattle from the previous turn |
| Long-term | Across sessions: extracted facts, preferences, summaries | The customer prefers window seats, so the agent offers one in next month's booking |

Long-term memory holds what the agent learned about a user; a knowledge base holds company content. Without memory, every session starts from nothing.

## The Model Context Protocol

The **Model Context Protocol (MCP)** is an open-source standard for connecting AI applications to external systems: data sources, tools and workflows. Its documentation compares it to a USB-C port: build an integration once, and any MCP-compatible application can use it, instead of a custom connector for every agent and every system.

| Role | What it is |
|---|---|
| MCP host | The AI application, such as an agent or an IDE assistant |
| MCP client | A component inside the host; one client per server connection |
| MCP server | A program that exposes **tools** (actions), **resources** (data) and **prompts** (templates) |

A local server runs on the same machine (stdio transport); a remote server is reached over the network (Streamable HTTP). MCP is a protocol, not a model, framework or AWS service.

The **Agent-to-Agent (A2A)** protocol is a different open standard: it lets agents discover and talk to **other agents**, even ones built on other frameworks. MCP connects an agent to tools and data; A2A connects agents to agents.

## Multi-agent patterns

Start with one agent. Add agents only when one prompt is doing too much, a specialist needs its own isolated context, or teams want to change roles independently.

| Pattern | How the path is decided | Fits |
|---|---|---|
| Supervisor (orchestrator) | One agent routes each request to specialist sub-agents, which it calls like tools, and combines their answers | A front door that delegates to billing, technical and sales specialists |
| Sequential workflow | Code calls agents in a fixed order and passes each result on | Extract, then analyze, then write a report |
| Graph | The developer defines nodes and edges: parallel branches, conditions, loops | A validation step that routes to "process" or "reject" |
| Swarm (peer collaboration) | Peer agents hand off tasks to each other; the path emerges from the work | Incident response, brainstorming |

Agents communicate through the orchestrator, through handoffs with shared context, through a shared state object, or across services with A2A. **Workflow orchestration** is choosing which of these controls the order: your code, the graph, or the agents themselves.

## Risks and controls

Agents act, so mistakes cost more than a wrong sentence.

| Risk | Control |
|---|---|
| A harmful or irreversible action (refund, payment, delete, deploy) | **Human approval** (human in the loop) before high-impact tools run |
| Too much access | Least-privilege permissions per tool; deterministic policies outside the agent's code |
| Malicious text in a web page or tool result steers the agent (prompt injection) | Treat tool output as data; guardrails; policy checks on every tool call |
| Runaway loops and cost | Turn limits, timeouts, token budgets |
| Hard to explain what happened | Tracing of every step and tool call |

A rule written only in the system prompt is not an enforcement boundary: the model may ignore it. Hard limits belong in policy and permissions.

Business uses: customer service agents that act (rebook, refund within limits), IT and HR help desks, research agents, coding agents and process automation.

## Where AWS fits

Details are in the AWS services lesson; know the names now.

- **Amazon Bedrock AgentCore**: a platform to deploy and operate agents built with any framework and any model. Runtime (serverless hosting with isolated sessions), Memory (short-term and long-term), Gateway (turns APIs and AWS Lambda functions into MCP tools), Identity (agent authentication and credentials), Policy (deterministic rules on tool calls), Observability, plus a managed harness.
- **Strands Agents**: an open-source SDK for building agents in code (Python, TypeScript, Rust), with tools, MCP, memory and the patterns above. Amazon Bedrock is its default model provider.
- **Amazon Bedrock Agents** is now Amazon Bedrock Agents Classic and has been closed to new customers since July 30, 2026. AWS recommends AgentCore instead.

## Exam traps

- **An agent for a fixed, repeated sequence.** A workflow is cheaper, faster and auditable.
- **"The model runs the tool."** The model requests a tool call; the application or service runs it.
- **MCP as a model, an agent framework or an AWS service.** It is an open protocol between AI applications and external systems.
- **MCP when agents must talk to other agents.** That is A2A.
- **Short-term memory for "remember the customer next month".** That is long-term memory.
- **A knowledge base as agent memory.** A knowledge base holds company content; memory holds what happened with this user.
- **A system prompt rule as the only protection for payments.** Use human approval and deterministic policy.
- **Many agents by default.** Each agent adds calls, cost and failure points; start with one.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "decides which steps to take", "calls APIs to complete the task" | AI agent |
| "steps are always the same", "must be predictable" | Fixed workflow |
| "remember preferences across sessions" | Long-term memory |
| "standard way to connect agents to tools and data sources" | Model Context Protocol (MCP) |
| "agents built on different frameworks must collaborate" | Agent-to-Agent (A2A) |
| "one agent routes requests to specialist agents" | Supervisor (orchestrator) pattern |
| "agents hand off work to each other" | Swarm |
| "a person must confirm before the refund is issued" | Human in the loop |
| "rules enforced outside the agent's code" | Policy in AgentCore |

## Read more

- [What is the Model Context Protocol?](https://modelcontextprotocol.io/docs/getting-started/intro)
- [MCP architecture overview](https://modelcontextprotocol.io/docs/learn/architecture)
- [What is Amazon Bedrock AgentCore?](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/what-is-bedrock-agentcore.html)
- [Add memory to your AgentCore agent](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/memory.html)
- [Choose a multi-agent pattern (Strands Agents)](https://strandsagents.com/docs/user-guide/sdk/multi-agent/multi-agent-patterns/)
