---
id: fm-evaluation
title: "Evaluating FMs and FM applications: methods, metrics and business alignment"
domain: fm
competency: fm-evaluation
order: 4
minutes: 17
---

## The idea

Generative output has no single right answer, so "is this model good?" needs three questions. Is the output good (accurate, relevant, safe)? Does the whole application work (does retrieval find the right passage, does the agent finish the task)? Does it pay off for the business (time saved, satisfied users, acceptable cost)? Evaluate before you choose a model, after every change to a prompt or a customization, and in production.

## Evaluation approaches

| Approach | How it works | Strength | Weakness |
|---|---|---|---|
| Human evaluation | People rate or compare responses | Judges tone, helpfulness, brand fit, subtle errors | Slow, costly, raters can disagree |
| Benchmark datasets | Standard prompt sets with known answers or labels | Comparable, repeatable, cheap to run | May not match your use case |
| Automatic metrics | A score computed against reference text (ROUGE, BLEU, BERTScore, accuracy) | Fast and objective | Needs reference answers; word overlap misses meaning |
| LLM-as-a-judge | A second model scores each response against criteria and explains the score | Close to human judgment at scale, no reference needed for many metrics | The judge model has its own biases and costs |

Use your own prompt dataset, built from real user questions with expected answers (ground truth), next to public benchmarks.

## Metrics to know

| Metric | Measures | Typical task |
|---|---|---|
| ROUGE (Recall-Oriented Understudy for Gisting Evaluation) | Overlap of words or n-grams between the generated text and a reference: how much of the reference the output covers | Summarization |
| BLEU (Bilingual Evaluation Understudy) | Precision of n-gram matches between generated and reference text | Machine translation |
| BERTScore | Semantic similarity of the generated and reference text, compared through embeddings, so paraphrases still score well | Summarization, any free text where wording varies |
| Accuracy, F1, exact match | Share of correct answers; F1 balances precision and recall of the words or labels | Classification, short question answering |
| Perplexity | How well the model predicts a sequence of tokens; lower is better | Training and fine-tuning progress |
| Toxicity, robustness | Harmful content; how much the output changes when the input is slightly perturbed | Safety and stability |

ROUGE and BLEU count shared words, so a correct answer in different words scores low. BERTScore and LLM-as-a-judge capture meaning.

## Amazon Bedrock Evaluations

Amazon Bedrock evaluates Bedrock models and knowledge bases, and also models and RAG sources outside Bedrock when you supply their responses.

| Job type | What it does |
|---|---|
| Automatic (programmatic) | Task types: general text generation, text summarization, question and answer, text classification. Metrics: accuracy, robustness, toxicity, on built-in datasets or your own. Summarization accuracy is computed with BERTScore, question and answer accuracy with F1. |
| Human-based | Your own work team (employees or subject matter experts) rates responses: thumbs up or down, Likert scale, ordinal ranking or choice buttons, for one model or a comparison. |
| LLM-as-a-judge | An evaluator model scores responses on built-in metrics: correctness, completeness, faithfulness, helpfulness, logical coherence, relevance, following instructions, professional style and tone, harmfulness, stereotyping, refusal. Custom metrics are possible. |
| RAG evaluation | Retrieve only: context relevance and context coverage. Retrieve and generate: adds correctness, completeness, faithfulness, citation precision and citation coverage, among others. Scores range from 0 to 1. |

## Evaluating FM applications

| Application | What to measure | Example signal |
|---|---|---|
| RAG | Retrieval quality and grounding | Context relevance (right passages found), faithfulness (no claims beyond the retrieved text), citation precision |
| Agents | Whether the task got done, and how | Goal success rate, tool selection accuracy, tool parameter accuracy |
| Workflows and chains | Each step and the end result | Step pass rate, end-to-end correctness, latency, cost per run |

**Amazon Bedrock AgentCore Evaluations** scores agent sessions, traces and tool calls with LLM-as-a-judge evaluators: built-in ones (such as goal success rate and tool selection accuracy), third-party and custom ones, including code-based evaluators in AWS Lambda. It runs on demand, in batch, or online against production traffic.

## Business objective metrics

A model that scores well can still fail the business. Define the business metric, measure a baseline, then compare (for example, an A/B test).

| Metric | Question it answers |
|---|---|
| Task completion rate | How many requests end with the user's goal met, without a human? |
| User satisfaction | Do users rate answers well (thumbs up, survey scores)? |
| Cost per interaction | Tokens, retrieval and infrastructure per answered request |
| Productivity | Time saved per task, tickets handled per agent |
| User engagement | Adoption, repeat use, conversation length |
| Conversion or deflection | Sales influenced; support cases solved without escalation |

## Exam traps

- **BLEU for summaries or ROUGE for translation.** ROUGE is recall-oriented for summarization; BLEU is precision-oriented for translation.
- **Only automatic word-overlap metrics for tone, brand voice or helpfulness.** Those need human evaluation or LLM-as-a-judge.
- **Human evaluation when the scenario says "thousands of responses", "fast", "LEAST effort".** Use automatic metrics or LLM-as-a-judge.
- **Evaluating only the model in a RAG application.** Wrong answers often come from retrieval; evaluate context relevance and faithfulness.
- **Model metrics as proof of business value.** Business value is task completion, satisfaction, cost per interaction and productivity.
- **Public benchmarks as the final test.** They show general ability; your own dataset shows fit for your use case.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "summarization quality against reference summaries" | ROUGE (or BERTScore) |
| "translation quality" | BLEU |
| "same meaning in different words" | BERTScore |
| "subjective quality", "brand voice", "subject matter experts" | Human evaluation (Bedrock human-based job) |
| "at scale, with explanations, without human reviewers" | LLM-as-a-judge |
| "does the knowledge base retrieve the right passages" | Bedrock RAG evaluation, retrieve only |
| "answers not supported by the documents" | Faithfulness |
| "did the agent complete the user's goal" | Task completion, goal success rate (AgentCore Evaluations) |
| "measure business value" | Task completion rate, user satisfaction, cost per interaction |

## Read more

- [Evaluate the performance of Amazon Bedrock resources](https://docs.aws.amazon.com/bedrock/latest/userguide/evaluation.html)
- [LLM-as-a-judge metrics in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/model-evaluation-metrics.html)
- [Evaluate the performance of RAG sources](https://docs.aws.amazon.com/bedrock/latest/userguide/evaluation-kb.html)
- [Review metrics for RAG evaluations](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-eval-llm-results.html)
- [Amazon Bedrock AgentCore Evaluations](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/evaluations.html)
