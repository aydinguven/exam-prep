---
id: gen-concepts
title: "GenAI concepts: tokens, embeddings, transformers, diffusion, the FM lifecycle and context"
domain: gen
competency: gen-concepts
order: 1
minutes: 10
---

## The idea

Generative AI (GenAI) creates new content (text, images, audio, video, code) instead of only predicting a label or a number. It runs on **foundation models (FMs)**: very large models pre-trained on broad, mostly unlabeled data, which can handle many tasks without being trained for each one. A **large language model (LLM)** is an FM for language.

The mental model: a text FM reads your input as tokens and predicts the next token, again and again, until the answer is complete. That picture explains what you pay for, why long answers are slow and why the context you send matters.

## Building blocks

| Term | Plain meaning |
|---|---|
| Token | The unit a model reads and writes: a word, part of a word ("-ed"), a punctuation mark or a common phrase. Tokenization splits text into tokens. |
| Context window | The most tokens a model can take into account in one request: instructions, documents, conversation history and its own answer. It varies by model; Amazon Nova 2 models support up to 1 million tokens. |
| Chunking | Splitting long documents into smaller pieces before they are embedded and stored, so a search returns only the relevant piece. Amazon Bedrock Knowledge Bases uses chunks of about 300 tokens by default. |
| Embedding | A vector that represents the meaning of a text, an image or other input. Inputs with similar meaning get vectors that are close together. |
| Vector | The list of numbers itself. A vector database stores vectors and finds the nearest ones to a query: semantic search ("car" finds "automobile") instead of keyword matching. |
| Parameters | The values the model learned in training. More of them usually means more capability, cost and latency. |

Embeddings power semantic search, recommendations and retrieval augmented generation (RAG), which finds chunks by embedding similarity and adds them to the prompt (designed in a later lesson).

## Model families

| Model type | How it works | Typical output |
|---|---|---|
| Transformer-based LLM | **Self-attention** weighs how much each part of the input matters when processing every other part, so the model keeps track of context across long passages. It generates by predicting the next token. | Text, code, summaries, chat |
| Multimodal model | Takes or produces more than one kind of data (text, images, video, audio) in one request | Describing an image, spoken conversation |
| Diffusion model | Learns by adding noise to data step by step and then reversing it. To generate, it starts from noise and removes it step by step, guided by the prompt. | Images and video |
| Embedding model | Turns input into a vector instead of generating content | Vectors for search and similarity |

Transformer and diffusion are architectures; multimodal describes inputs and outputs, so one model can be both. Generative adversarial networks (GANs) and variational autoencoders (VAEs) are older designs that appear as distractors.

Use cases in the exam guide: summarization, AI assistants, translation, code generation, customer service agents, image, video and audio generation, search and recommendation engines. Each needs the right modality: pictures need an image-generation model, not a text-only LLM.

## The FM lifecycle

| Stage | What happens |
|---|---|
| Data selection | Curate data: broad unlabeled data for pre-training, smaller task data for fine-tuning |
| Model selection | Pick an existing FM by modality, quality, latency and cost |
| Pre-training | Train on vast unlabeled data with self-supervised learning. It costs millions of dollars, so model providers do it, rarely their customers |
| Fine-tuning | Adapt a pre-trained model to a task or domain with your own data |
| Evaluation | Measure quality, safety and business fit with benchmarks, human review or a judge model |
| Deployment | Serve the model for inference: a managed API or your own endpoint |
| Feedback | Collect user ratings and monitoring data, then improve prompts, data or the model and go round again |

The lifecycle is a loop. Most businesses enter at model selection and adapt an existing FM with prompts, RAG or fine-tuning instead of pre-training one.

## Token-based pricing

Managed models such as those on Amazon Bedrock bill per token, with separate prices for **input tokens** (everything you send) and **output tokens** (what the model writes). Output tokens usually cost more per token than input tokens, and prices differ by model and by AWS Region. Image-generation models are usually priced per image instead.

| Driver | Effect on cost | Effect on latency |
|---|---|---|
| Long prompt (instructions, documents, history) | More input tokens on every call | More to process before the answer starts |
| Long answer | More output tokens | Longer, because output is generated one token at a time |
| Larger model | Higher price per token | Usually slower |
| The same long prefix on every call (system prompt, a shared document) | Prompt caching can cut input token cost | Prompt caching can cut response time |

Levers: shorter prompts, a maximum output length, and the smallest model that meets the quality bar. Self-hosted models are billed for instance uptime instead of tokens.

## Context engineering

Prompt engineering is how you word a request. **Context engineering** decides what goes into the context window on each call, and what stays out:

- Instructions (system prompt): role, rules, output format
- Retrieved data: the few chunks relevant to this question
- Conversation history: recent turns, or a summary of older ones
- Tool results: outputs of the API calls an agent made
- Examples: a few sample inputs and outputs

More is not always better. Every extra token costs money and time, the window has a hard limit, and irrelevant or conflicting text distracts the model and lowers answer quality. So retrieve only relevant chunks, summarize old history, and keep bulky tool results out until needed.

## Exam traps

- **"A token is a word."** A token can be part of a word or a punctuation mark. Token count drives price and context limits.
- **Pre-training for one company's use case.** Pre-training builds a model from scratch on vast data. A business adapts an existing FM.
- **Embeddings as content for users.** An embedding model returns vectors for search, not text.
- **Mixing up the architectures.** Starting from noise and removing it is diffusion (images). Predicting the next token with attention is a transformer LLM (text).
- **"The context window is large, so send everything."** More input tokens raise cost and latency and can lower accuracy.
- **Cutting the prompt to fix slow long answers.** Output tokens come one at a time; limit the output length.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "unit of text the model processes", "billed per input and output token" | Tokens |
| "find documents with a similar meaning", "semantic search" | Embeddings and a vector store |
| "split long documents before indexing" | Chunking |
| "maximum amount of text the model can consider" | Context window |
| "generate images from a description", "adds and removes noise" | Diffusion model |
| "understands images and text in the same request" | Multimodal model |
| "weighs the relationships between words", "predicts the next word" | Transformer-based LLM, self-attention |
| "decide what goes into the prompt on each call" | Context engineering |

## Read more

- [Amazon Bedrock key terminology](https://docs.aws.amazon.com/bedrock/latest/userguide/key-definitions.html)
- [What is generative AI?](https://aws.amazon.com/what-is/generative-ai/)
- [How content chunking works for knowledge bases](https://docs.aws.amazon.com/bedrock/latest/userguide/kb-chunking.html)
- [Prompt caching for faster model inference](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-caching.html)
- [GENCOST03-BP01 Optimize prompt token length](https://docs.aws.amazon.com/wellarchitected/latest/generative-ai-lens/gencost03-bp01.html)
