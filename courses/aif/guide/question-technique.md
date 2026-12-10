---
id: question-technique
title: Question technique
---

Most questions have the same build: a short business situation, one or two needs hidden in it, and a last sentence that says what to choose. Wrong answers are usually real services or real techniques that miss one need.

## Read the last sentence first

The last sentence tells you what kind of answer is wanted: a service, a technique, a term or a metric. Then read the situation and mark every need.

| The question says | What decides |
|---|---|
| LEAST operational overhead / with the least effort | A managed AI service or Amazon Bedrock wins over training or hosting a model yourself. A ready-made feature wins over custom code. |
| MOST cost-effective | The cheapest approach that still meets every need: prompt engineering before RAG, RAG before fine-tuning, fine-tuning before training from scratch. |
| without retraining the model / with the latest data | Retrieval augmented generation or a better prompt, not fine-tuning. |
| Which term describes | Match the definition exactly; the wrong options are related terms with a different meaning. |
| Which metric | The task type decides: classification, regression, summarization, translation, or a business outcome. |
| MOST secure / to protect sensitive data | Least privilege, encryption, private connectivity, guardrails, and data that never leaves the account's control. |

## Needs hide in single words

| Word in the situation | What it points to |
|---|---|
| no ML expertise, pre-trained, API | A managed AI service such as Comprehend, Textract or Rekognition, or a model in Amazon Bedrock |
| scanned forms, invoices, tables | Amazon Textract |
| sentiment, entities, key phrases in text | Amazon Comprehend |
| speech to text / text to speech | Amazon Transcribe / Amazon Polly |
| company documents, cite sources, up to date | RAG with Amazon Bedrock Knowledge Bases |
| consistent, focused, factual answers | A low temperature |
| varied, creative | A higher temperature or top P |
| labeled examples, predict a category | Supervised learning, classification |
| no labels, find groups | Unsupervised learning, clustering |
| block topics, filter harmful content, mask PII | Amazon Bedrock Guardrails |
| unfair results for one group of people | Bias: check the data and labels, compare results per subgroup, have people audit them |
| document what a model is for and how it was evaluated | Amazon SageMaker Model Cards |
| takes actions, calls tools, plans steps | An agent |
| audit API calls / compliance reports from AWS | AWS CloudTrail / AWS Artifact |

The lessons have a table like this for every topic, under "How the exam asks it".

## Eliminate, then choose

1. Strike every option that misses a stated need. Usually two go at once.
2. Between the remaining two, apply the last sentence: which needs less effort, costs less, or matches the definition more exactly?
3. If both still seem right, reread the situation for a word you skipped. The difference is in the text.

An option is not wrong because it is unfamiliar, and not right because it sounds more advanced. Training a model when a managed service already does the job is a common wrong answer.

## Multiple-response questions

A question that asks for two answers says so. You get the mark only when both are right. Treat each option as its own true-or-false statement against the situation.

## Time

90 minutes for 65 questions is about 80 seconds each. Most questions are short; a few take two minutes.

- Answer every question on the first pass, also when you are unsure, and flag it. An unanswered question is wrong; a guess between two is right half the time.
- Do not spend more than two minutes on any question on the first pass.
- Use the time left for the flagged questions only. Change an answer when you find a need you missed, not because of doubt.
