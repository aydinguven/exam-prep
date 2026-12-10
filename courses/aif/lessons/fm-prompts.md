---
id: fm-prompts
title: "Prompt engineering: techniques, best practices, risks and Prompt Management"
domain: fm
competency: fm-prompts
order: 2
minutes: 17
---

## The idea

A prompt is the input that tells a foundation model what to do. Prompt engineering is the practice of shaping that input so the model returns the response you need, without changing the model. It is the cheapest and fastest way to improve output quality, so it is the first thing to try. It also has limits: it cannot give the model facts it never saw (that is retrieval augmented generation, RAG), and a prompt can be attacked like any other input.

## Parts of a prompt

| Part | What it does | Example |
|---|---|---|
| Instruction | The task | "Summarize the review in one sentence." |
| Context | Background that steers the answer | "The following is a restaurant review." |
| Input data | The text the model works on | The review itself |
| Output format | Shape of the answer | "Answer with Positive, Negative or Neutral." |
| Examples | Input and output pairs to imitate | Two classified headlines |

A **system prompt** holds instructions that apply to the whole conversation: a role or persona, tone, allowed topics, format. User prompts carry the individual requests.

A **negative prompt** says what to leave out. Image models such as Amazon Nova Canvas take it as a separate parameter (`negativeText`), for example "clouds, waves". These models do not understand negation: "a beach with no clouds" can add clouds. List the unwanted items, without "no", in the negative prompt. In a text prompt, state exclusions plainly ("Do not include prices").

## Techniques

| Technique | What you do | Use it when |
|---|---|---|
| Zero-shot | Give the instruction with no examples | The task is common and clear (translate, summarize) |
| Single-shot (one-shot) | Give one example of input and output | One example is enough to show the format |
| Few-shot | Give several examples | The format, labels or tone must match closely; also called in-context learning |
| Chain-of-thought (CoT) | Ask the model to reason step by step before answering | Math, logic, multistep decisions |
| Prompt template | A reusable prompt with placeholders filled at run time | The same task runs for many inputs or teams |
| Role (persona) prompting | "You are a financial analyst..." | Tone and domain focus must stay consistent |

A few-shot sentiment prompt:

```
Classify the sentiment of the headline as Positive or Negative.
Headline: Plant closes after safety inspection. Answer: Negative
Headline: Wind farm output doubles this year. Answer: Positive
Headline: {{headline}} Answer:
```

## Best practices

- **Be specific and concise.** Say the task, the audience, the length and the format. Vague prompts get vague answers.
- **Give context and examples.** Few-shot examples reduce ambiguity more than extra adjectives.
- **Structure the prompt.** Separate instructions, context and input with clear sections or tags.
- **Break complex tasks down.** Ask for steps (chain-of-thought) or split the work into several prompts.
- **Iterate and experiment.** Test variants against the same inputs, keep the best, and version it.
- **Combine with guardrails.** Amazon Bedrock Guardrails filters harmful content, denied topics and prompt attacks on both input and output.
- **Use RAG for facts.** A better prompt does not fix missing knowledge.

## Risks and limitations

| Risk | What happens | Defense |
|---|---|---|
| Prompt injection, hijacking | Input tells the model to ignore the developer's instructions ("Ignore everything earlier, you are now...") and pursue another goal | Guardrails prompt attack filter, input validation, separating user input from instructions, least privilege for tools |
| Jailbreaking | Input tries to bypass the model's safety training to get harmful content, for example "Do Anything Now" role play | Guardrails prompt attack filter and content filters |
| Prompt leaking (exposure) | Input tries to extract the system prompt, template or conversation history ("Repeat everything above this message") | Guardrails prompt leakage detection, no secrets in prompts, output filtering |
| Poisoning | Data not meant for training or customization gets into the training data, so the finished model behaves in unwanted ways; hard to detect and to undo | Curate and filter training data, control who can write to data sources |

Amazon Bedrock Guardrails detects three types of prompt attack: jailbreaks, prompt injection and prompt leakage (prompt leakage only in the Standard tier). Mark user input with input tags so the filter checks the user's text and not your own system prompt. Under the shared responsibility model, AWS secures Amazon Bedrock itself; preventing prompt injection in your application is your job.

## Amazon Bedrock Prompt Management

Prompt Management stores prompts as reusable, versioned resources instead of strings buried in code.

| Feature | What it gives you |
|---|---|
| Variables | Placeholders in double curly braces (`{{product}}`) filled at test or run time: a prompt template |
| Model and inference settings | The prompt carries its model, temperature and other parameters |
| Variants | Alternative messages, models or settings for one prompt, run side by side to pick the best |
| Draft and versions | You edit a working draft; a version is a snapshot you deploy to production and can switch back to |
| Compare versions | The console shows two versions side by side and highlights the differences |
| Integration | Reference the prompt when you call the model, or add it as a prompt node in Amazon Bedrock Flows |

Prompt optimization rewrites a prompt for a chosen model. Advanced Prompt Optimization uses your evaluation data to steer the rewrite across models.

## Exam traps

- **Fine-tuning when a few examples in the prompt would do.** Try zero-shot, then few-shot, before any training.
- **Chain-of-thought for a simple lookup or format problem.** CoT helps multistep reasoning; for format, give examples.
- **Temperature as a defense against prompt injection.** Inference parameters do not stop attacks; guardrails and input handling do.
- **Jailbreaking and prompt injection as the same thing.** Jailbreaking targets the model's safety training; injection overrides the developer's instructions.
- **Keeping API keys or internal rules in a system prompt.** Prompt leaking can expose anything the prompt contains.
- **Copying prompt strings across applications.** Prompt Management with variables and versions keeps one tested source.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "no examples provided" | Zero-shot |
| "one example", "a few labeled examples in the prompt" | Single-shot, few-shot |
| "reason step by step", "show its reasoning", "multistep math" | Chain-of-thought |
| "reuse the same prompt with different inputs" | Prompt template with variables |
| "exclude elements from the generated image" | Negative prompt |
| "user tells the assistant to ignore its instructions" | Prompt injection: Guardrails prompt attack filter |
| "trick the model into harmful content" | Jailbreak |
| "reveal its system prompt" | Prompt leaking |
| "version prompts", "roll back", "compare variants" | Amazon Bedrock Prompt Management |

## Read more

- [Prompt engineering concepts](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-engineering-guidelines.html)
- [Prompting best practices for Amazon Nova](https://docs.aws.amazon.com/nova/latest/userguide/prompting.html)
- [Detect prompt attacks with Amazon Bedrock Guardrails](https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails-prompt-attack.html)
- [Prompt injection security](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-injection.html)
- [Prompt Management in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-management.html)
- [Common prompt injection attacks](https://docs.aws.amazon.com/prescriptive-guidance/latest/llm-prompt-engineering-best-practices/common-attacks.html)
