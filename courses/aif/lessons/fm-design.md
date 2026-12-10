---
id: fm-design
title: "Designing FM applications: model choice, inference parameters, RAG and customization cost"
domain: fm
competency: fm-design
order: 1
minutes: 18
---

## The idea

A foundation model (FM) application has four design decisions: which model, how it is called, where its knowledge comes from, and how far you change the model itself. Most questions describe a business need and ask which lever fits it at the lowest cost or effort.

Start with the cheapest lever that meets the requirement: a suitable model and a good prompt. Add retrieval augmented generation (RAG) when answers need your own or current data. Change model weights only when behavior, not knowledge, is the problem.

## Choosing a foundation model

| Criterion | What to check |
|---|---|
| Modality | What goes in and what comes out: text, images, video, speech, embeddings. "Reads photos of receipts" needs image input. |
| Cost | Price per input and output token, or a commitment such as Provisioned Throughput. Smaller models cost less. |
| Latency | Smaller models answer faster. Live chat and voice need low latency more than deep reasoning. |
| Model size and complexity | Larger models handle harder reasoning; simple classification or extraction rarely needs one. |
| Multilingual | The languages the model supports. |
| Input and output length | The context window (how much fits in one request) and the maximum output. A 300-page contract needs a long context window. |
| Customization | Whether the model can be fine-tuned or distilled, if you will need that. |
| Prompt caching | Caches a long, repeated prefix (a manual, a system prompt) to cut latency and input token cost. |

Prompt caching in Amazon Bedrock is optional and depends on the model. Implicit caching reuses a matching prefix automatically, best effort; explicit caching uses cache points you mark in the request. Put static content first and the changing question last.

## Inference parameters

They change how the model picks each next token. Defaults and ranges differ by model.

| Parameter | Lower value | Higher value |
|---|---|---|
| Temperature | Most likely tokens: more deterministic, consistent answers | Flatter probabilities: more varied, creative answers |
| Top K (number of candidate tokens) | Fewer candidates | More candidates, including unlikely ones |
| Top P (share of cumulative probability) | Only the most probable share | A larger share, so less likely tokens appear |
| Maximum length (max tokens) | Shorter, cheaper responses; can cut an answer off | Longer responses allowed |

A **stop sequence** is a string that ends generation as soon as the model produces it. For classification, extraction or factual answers, lower the temperature; for brainstorming, raise it. Temperature adds no knowledge: a model that lacks a fact will not find it at temperature 0.

## RAG and Amazon Bedrock Knowledge Bases

RAG retrieves relevant passages from your data at question time and adds them to the prompt, so the model answers from current, company-specific content without retraining.

1. **Chunk**: documents are split into pieces.
2. **Embed**: an embeddings model turns each chunk into a vector, a list of numbers that captures meaning.
3. **Store**: vectors go into a vector index, linked to the source document.
4. **Retrieve**: the question is embedded and the most similar chunks are found.
5. **Augment and generate**: the chunks are added to the prompt, and the FM answers, citing its sources.

Business uses: support assistants over product manuals, contract and policy Q&A, internal search that answers in sentences. RAG reduces hallucinations, and updating the data source is enough when documents change.

**Amazon Bedrock Knowledge Bases** runs this pipeline. In a **Managed Knowledge Base**, Bedrock handles ingestion, indexing, storage and retrieval, with connectors such as Amazon S3, SharePoint, Confluence and Google Drive. In a **customer-managed knowledge base**, you choose and run the vector store:

| Vector store | When it fits |
|---|---|
| Amazon OpenSearch Serverless, Amazon OpenSearch Service managed clusters | General-purpose vector search; the only options that store binary vectors |
| Amazon Aurora PostgreSQL (pgvector extension) | You already run PostgreSQL and want vectors next to relational data |
| Amazon Neptune Analytics | GraphRAG: answers that depend on relationships between entities |
| Amazon S3 Vectors | Lowest-cost storage for large vector sets queried infrequently, sub-second queries |
| Pinecone, Redis Enterprise Cloud, MongoDB Atlas | Third-party stores the company already uses |

Amazon RDS for PostgreSQL also supports pgvector, and Amazon DocumentDB and Amazon MemoryDB offer vector search.

## The customization cost ladder

| Approach | Changes weights? | Data needed | Cost and effort |
|---|---|---|---|
| Prompt engineering, in-context learning | No | A few examples in the prompt | Lowest; longer prompts cost more per call |
| RAG | No | Your documents | Low to medium: embeddings, vector store |
| Fine-tuning | Yes | Labeled prompt-response pairs | Medium: training, storage, hosting |
| Distillation | Yes (student) | Prompts; a teacher model writes responses | Training, then cheaper, faster inference |
| Continued pre-training | Yes | Large volumes of unlabeled domain text | High |
| Pre-training from scratch | New model | Huge unlabeled datasets | Highest |

Amazon Bedrock bills customization for training (tokens processed times epochs) plus monthly model storage. The custom model then needs Provisioned Throughput or, for supported models, an on-demand custom model deployment.

## Where agents fit

An AI agent uses an FM to plan the steps of a task and call tools (APIs, AWS Lambda functions, knowledge bases) to act, not only to answer. Use one when the scenario says "check the order and start a return", "update the ticket", or chains several systems. Business uses: customer service that resolves requests end to end, IT operations, claims processing.

**Amazon Bedrock AgentCore** is the AWS platform to build, deploy and operate agents with any framework and model. Amazon Bedrock Agents is now Amazon Bedrock Agents Classic and closed to new customers from July 30, 2026.

## Exam traps

- **Fine-tuning to add facts that change often.** Each change needs a new training job; RAG reads the current documents.
- **Higher temperature to make answers more accurate.** Temperature controls randomness, not knowledge.
- **A larger model when the scenario stresses latency or cost.** A smaller model that handles the task wins.
- **Continued pre-training or pre-training for a small dataset.** Both need large unlabeled corpora and cost the most.
- **A knowledge base alone when the assistant must take actions.** Retrieval returns information; an agent with tools performs steps.
- **An image generation model for image input.** Check input and output modality separately.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "same response every time", "deterministic" | Lower temperature |
| "more creative", "more varied" | Higher temperature |
| "limit response length", "control output cost" | Maximum tokens |
| "same long document in every request" | Prompt caching |
| "company documents", "up to date", "cite sources" | RAG with Amazon Bedrock Knowledge Bases |
| "relationships between entities", "GraphRAG" | Amazon Neptune Analytics |
| "already uses PostgreSQL" | pgvector on Aurora or RDS for PostgreSQL |
| "lowest cost vector storage", "infrequent queries" | Amazon S3 Vectors |
| "LEAST cost", "no training data" | Prompt engineering |
| "take actions in other systems" | An AI agent (Amazon Bedrock AgentCore) |

## Read more

- [Influence response generation with inference parameters](https://docs.aws.amazon.com/bedrock/latest/userguide/inference-parameters.html)
- [Prompt caching for faster model inference](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-caching.html)
- [Amazon Bedrock Knowledge Bases](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base.html)
- [Prerequisites for using a vector store you created for a knowledge base](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-setup.html)
- [Customize your model in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/custom-models.html)
- [What is Amazon Bedrock AgentCore?](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/what-is-bedrock-agentcore.html)
