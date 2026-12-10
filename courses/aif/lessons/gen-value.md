---
id: gen-value
title: "Capabilities, limitations, model choice and business value of GenAI"
domain: gen
competency: gen-value
order: 3
minutes: 9
---

## The idea

GenAI is flexible and fast, but its answers are probabilities, not guarantees. Three decisions follow, and the exam asks all three:

1. Does GenAI fit this problem, or is rules-based code or traditional machine learning (ML) the better tool?
2. Which model fits, given the task, the budget, the latency target and the rules the business must follow?
3. How will the business know it worked? Measure outcomes in business terms, not only model scores.

## Advantages

| Advantage | What it means in practice |
|---|---|
| Adaptability | One foundation model (FM) handles many tasks (summarize, classify, draft, translate) and switches task with a new prompt instead of a new model |
| Responsiveness | Answers in seconds, around the clock, and scales with demand |
| Conversational interface | Users ask in plain language and refine with follow-up questions; no query language or menu tree |
| Content generation | Drafts text, code, images and summaries at a volume people cannot match |
| Works on unstructured data | Reads emails, contracts, transcripts and images that older systems could not use directly |

## Limitations

| Limitation | What it means | Typical mitigation |
|---|---|---|
| Hallucination | A confident answer that is false or not supported by any source | Ground answers in your data with retrieval augmented generation (RAG), ask for citations, check grounding with guardrails, human review |
| Inaccuracy | Wrong facts, arithmetic or reasoning steps even without inventing anything | Tools for calculation, validation of outputs, evaluation before launch |
| Nondeterminism | The same prompt can give different answers on different runs | Lower temperature, fixed output formats, test suites; it cannot be removed completely |
| Interpretability | You cannot trace why the model produced an answer; the model is a black box | Use an interpretable traditional ML model where every decision must be explained |
| Knowledge cutoff | Training data is static, so the model knows nothing after a certain date | RAG or tools that fetch current data |
| Cost and latency at scale | Every call costs tokens and time; costs grow with volume and prompt size | Smaller models, shorter prompts, batch processing |

Bias, toxicity and intellectual property risks also apply; they are covered in the responsible AI domain.

## When GenAI is the wrong tool

| Need | Better choice |
|---|---|
| An exact, repeatable result: tax, interest, invoice totals | Rules or ordinary code |
| A regulator requires a clear reason for each decision, such as a credit decision | An interpretable traditional ML model |
| A numeric prediction from tabular history: churn, demand, fraud score | Traditional ML: cheaper and easier to measure |
| Millions of low-value calls where any error is costly and no one reviews | Probably no AI; do a cost-benefit analysis first |

## Choosing a model

| Factor | Question to ask |
|---|---|
| Type and modality | Which inputs and outputs: text, images, speech, video, embeddings? |
| Performance | How well does it do **this** task on **our** data? Public benchmarks are only a first filter |
| Capabilities | Does it support reasoning, tool use, our languages, structured output? |
| Context length | Do the documents and conversation fit, and is the maximum output long enough? |
| Latency | Real-time chat needs fast responses; overnight batch jobs do not |
| Cost | Price per input and output token, multiplied by expected volume |
| Model size and complexity | Larger models are usually more capable but slower and more expensive |
| Customization | Can it be fine-tuned or distilled if prompting is not enough? |
| Constraints and compliance | Available in our AWS Region? Meets data residency rules? License terms of an open-weight model acceptable? |

The rule: test candidates against a set of your own prompts with known good answers, start with the **smallest model that meets the quality bar**, and move up only if it fails. Amazon Bedrock Evaluations compares models on your data. Amazon Bedrock intelligent prompt routing sends each request to the model in one family that it predicts will answer best, to balance quality and cost. Recheck the choice when new models arrive.

## Measuring business value

| Metric | What it shows |
|---|---|
| Accuracy | Share of outputs that are correct against a reference answer. Necessary, but not a business result by itself |
| Efficiency | Time or cost saved per task: handling time per support case, documents processed per hour |
| Return on investment (ROI) | Value gained compared with total cost: tokens, build, operation, review |
| Conversion rate | Share of visitors who take the desired action, such as buying, after AI-written content or recommendations |
| Average revenue per user (ARPU) | Revenue divided by the number of users; rises with upselling and personalization |
| Customer lifetime value (CLV) | Total revenue expected from one customer over the whole relationship; rises with retention |
| Cross-domain performance | How well one model serves different tasks and departments, so the business needs fewer separate models |

Measure a baseline before launch and compare after, ideally with an A/B test. A model with higher accuracy that adds no revenue, saves no time and lowers no cost has not created business value.

## Exam traps

- **"Set temperature to 0 to stop hallucinations."** It makes outputs less varied, not true. Grounding in sources reduces hallucinations.
- **Fine-tuning to fix a knowledge cutoff.** Current facts come from RAG or tools; the next change makes a fine-tuned model outdated again.
- **The largest model by default.** It costs more and responds slower; pick the smallest one that meets the bar.
- **A public leaderboard as the deciding test.** Your own data and task decide.
- **GenAI for exact calculations or fully explained decisions.** Use code or interpretable ML.
- **Model accuracy as proof of business value.** Business value is revenue, cost or time, measured against a baseline.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "confident but invented answer", "cites a policy that does not exist" | Hallucination |
| "same question, different answers" | Nondeterminism |
| "cannot explain why the model decided" | Interpretability limit |
| "does not know about last month's changes" | Knowledge cutoff; use RAG |
| "must produce exactly the same calculation every time" | Not GenAI: rules or code |
| "MOST cost-effective model that meets the accuracy target" | Smallest model that passes your evaluation |
| "data must stay in the EU", "license terms" | Compliance and constraints in model selection |
| "share of shoppers who buy", "revenue per customer over time" | Conversion rate, CLV |

## Read more

- [What are AI hallucinations?](https://aws.amazon.com/what-is/ai-hallucinations/)
- [GENCOST01-BP01 Right-size model selection to optimize inference costs](https://docs.aws.amazon.com/wellarchitected/latest/generative-ai-lens/gencost01-bp01.html)
- [GENPERF02-BP03 Select and customize the appropriate model for your use case](https://docs.aws.amazon.com/wellarchitected/latest/generative-ai-lens/genperf02-bp03.html)
- [Evaluate the performance of Amazon Bedrock resources](https://docs.aws.amazon.com/bedrock/latest/userguide/evaluation.html)
- [Understanding intelligent prompt routing in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-routing.html)
