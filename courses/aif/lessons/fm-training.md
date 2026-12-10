---
id: fm-training
title: "Training and fine-tuning: pre-training, fine-tuning, continued pre-training, distillation and data"
domain: fm
competency: fm-training
order: 3
minutes: 17
---

## The idea

A foundation model (FM) is built in stages. **Pre-training** teaches general language (or images) from a huge amount of unlabeled data. Later stages adapt that general model to a domain, a task, a style or human preferences, each with less data and less cost. The exam asks which stage fits a scenario, and the deciding words are almost always about the data: labeled or unlabeled, how much, and what the company wants to change.

Every stage on this page changes the model's weights. If the need is current facts or citations, use retrieval augmented generation (RAG) instead; if a better prompt would do, no training is needed at all.

## Training stages

| Stage | Data | What it changes | Cost |
|---|---|---|---|
| Pre-training | Huge unlabeled corpora; self-supervised (the model predicts the next token of real text) | Builds the model's general knowledge from scratch | Highest: compute, time, expertise |
| Continued pre-training | Large volumes of unlabeled domain text (legal, medical, technical) | Deepens domain knowledge and vocabulary | High; usually followed by instruction tuning |
| Fine-tuning (supervised) | Labeled prompt-response pairs | Performance on specific tasks, format, tone | Medium |
| Reinforcement learning from human feedback (RLHF) | Humans rank or rate model responses | Aligns answers with human preferences | Needs human reviewers and a reward model |
| Distillation | Prompts; a large teacher model writes the responses | A smaller student model learns the teacher's behavior for a use case | Training cost, then cheaper, faster inference |

**Transfer learning** is the general idea behind all of this: reuse what a model learned on one large task as the starting point for another, instead of training from zero. Fine-tuning a pre-trained FM is transfer learning.

## Fine-tuning methods

| Method | Training data | Use it when |
|---|---|---|
| Instruction tuning (instruction-based fine-tuning) | Prompt-response pairs phrased as instructions | The model must follow a task or answer format reliably |
| Domain adaptation fine-tuning | Domain-specific text | The model must handle industry jargon and terms |
| Reinforcement fine-tuning | Prompts plus a reward function that scores responses | Quality can be measured (a grader, rules, a judge model), and labeled answers are expensive to collect |
| Preference training (RLHF, DPO) | Preferred and rejected response pairs or human rankings | Responses must match human judgment of quality, tone or safety |

On Amazon SageMaker AI, you can also choose how much of the model to update: **LoRA** (low-rank adaptation) trains a small set of adapter weights at lower cost; **full fine-tuning** updates all weights.

In RLHF, people compare several responses to the same prompt. Their preferences train a **reward model**, which then scores the FM's outputs during reinforcement learning.

## Preparing the data

| Concern | What it means |
|---|---|
| Curation and quality | Remove duplicates, errors, irrelevant and harmful content before training. |
| Size | Enough examples to cover the task; Amazon Bedrock enforces minimum and maximum record counts per model. |
| Labeling | Correct, consistent prompt-response pairs, often written or checked by subject matter experts. |
| Representativeness | Covers the real inputs, languages, customer groups and edge cases, so the model is not biased toward a subset. |
| Governance | You have the right to use the data; personal data is removed or masked; lineage is recorded. |
| Split | A training set and a validation set to check how well the model generalizes. |
| Poisoning | Data not meant for training must not get in: control and filter sources. |

In Amazon Bedrock, training and validation data are JSON Lines (`.jsonl`) files in Amazon S3, one record per line, in the format that the model and method require.

## Customization on AWS

| Option | What it offers |
|---|---|
| Amazon Bedrock model customization | Supervised fine-tuning, reinforcement fine-tuning, and distillation, on a documented list of models; fully managed, least setup |
| Amazon Bedrock Custom Model Import | Bring open-weight models you customized elsewhere and invoke them in Bedrock |
| Amazon SageMaker AI | SageMaker JumpStart fine-tuning (instruction-based and domain adaptation) and model customization with SFT, DPO, RFT and distillation, as serverless jobs, training jobs or SageMaker HyperPod clusters; full control |

Facts that the exam tests:

- **Billing in Bedrock**: training is charged by tokens processed (tokens in the training data times the number of epochs), plus monthly storage per custom model.
- **Inference for a custom model**: purchase **Provisioned Throughput** (dedicated capacity), or for supported models, create an **on-demand custom model deployment** and pay per use.
- **Distillation in Bedrock**: you pick a teacher and a student model and supply prompts (or invocation logs); Bedrock generates the teacher's responses and fine-tunes the student. Teacher inference is billed at on-demand rates. Only you can access the distilled model.
- **Reinforcement fine-tuning in Bedrock**: you define reward functions with AWS Lambda or a model-as-a-judge grader instead of labeled answers.
- **Continued pre-training**: older study material lists it as an Amazon Bedrock option; the current Bedrock customization page lists the three methods above. AWS documents continued pre-training for Amazon Nova models as a Nova customization technique.

## Exam traps

- **Fine-tuning with unlabeled documents.** Supervised fine-tuning needs labeled prompt-response pairs; raw domain text points to continued pre-training or domain adaptation.
- **Continued pre-training for a few hundred examples.** It needs large volumes of text; a small labeled set is fine-tuning.
- **Pre-training from scratch for a company use case.** Adapting an existing FM is almost always cheaper.
- **Fine-tuning to keep facts current.** Retrain for every change, or use RAG.
- **Distillation to improve the large model.** Distillation produces a smaller, faster, cheaper student; it does not upgrade the teacher.
- **Calling a custom Bedrock model like a base model.** It needs Provisioned Throughput or an on-demand custom model deployment first.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "large amount of unlabeled domain text", "industry vocabulary" | Continued pre-training or domain adaptation |
| "labeled examples", "prompt-response pairs", "specific task or format" | Supervised fine-tuning (instruction tuning) |
| "smaller, faster, cheaper model with similar accuracy" | Distillation |
| "human reviewers rank responses", "align with human preferences" | RLHF |
| "define what a good answer is with a scoring function" | Reinforcement fine-tuning |
| "reuse a pre-trained model for a new task" | Transfer learning |
| "LEAST operational overhead to fine-tune" | Amazon Bedrock model customization |
| "full control over training", "open-source model from JumpStart" | Amazon SageMaker AI |
| "data must cover all customer groups" | Representative training data |

## Read more

- [Customize your model in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/custom-models.html)
- [Customize a model with distillation in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/model-distillation.html)
- [Set up inference for a custom model](https://docs.aws.amazon.com/bedrock/latest/userguide/model-customization-use.html)
- [Model customization in Amazon SageMaker AI](https://docs.aws.amazon.com/sagemaker/latest/dg/customizing-models.html)
- [Continued pre-training for Amazon Nova](https://docs.aws.amazon.com/nova/latest/nova2-userguide/nova-cpt.html)
- [What is RLHF?](https://aws.amazon.com/what-is/reinforcement-learning-from-human-feedback/)
