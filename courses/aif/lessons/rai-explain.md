---
id: rai-explain
title: "Transparency and explainability: Model Cards, human review and human-centered design"
domain: rai
competency: rai-explain
order: 2
minutes: 9
---

## The idea

When a model refuses a loan or flags a medical scan, the customer, the regulator and the business all ask the same question: why? Two related ideas answer it.

- **Transparency** is openness about the system as a whole: that AI is in use, what data it was built on, what it is meant for and where it fails. AWS defines it as enabling stakeholders to make informed choices about how they engage with an AI system.
- **Explainability** is the ability to say why the system produced a particular output, in terms a person can understand and evaluate.

A model can be explainable in two ways: it is simple enough to read directly, or a separate tool explains it after the fact.

## Interpretable models and opaque models

| | Interpretable by design (transparent) | Opaque ("black box") |
|---|---|---|
| Examples | Linear and logistic regression, decision trees, rule-based systems | Deep neural networks, foundation models, large ensembles |
| How you see why | Read the model: the weight of each feature, the path through the tree | Explain it afterwards (post hoc) with feature attributions or example outputs |
| Strength | Easy to explain, audit and defend | Usually higher accuracy on complex data such as text, images and speech |
| Weakness | May not capture complex patterns | The reasoning is not directly visible |

**Feature attribution** assigns each input feature a score for how much it pushed a prediction up or down. A **global** score describes the model across all inputs ("income matters most"); a **local** score explains one prediction ("this loan was refused mainly because of debt level"). SHAP (Shapley values) is the common method. Amazon SageMaker Clarify, the SageMaker AI feature that computed SHAP attributions, is now closed to new customers; AWS points them to the open-source SHAP library that Clarify itself uses.

For generative AI, explanation looks different: show the **sources** an answer used (citations from a knowledge base), a **confidence** indicator, or the reasoning steps.

## Tradeoffs

| Tradeoff | What it means | How to decide |
|---|---|---|
| Interpretability and performance | The simplest, most explainable model may be less accurate; the most accurate model may be opaque | When stakeholders must understand exactly how each decision is made (lending, hiring, healthcare), favor an interpretable model if its accuracy is acceptable; otherwise add post hoc explanations |
| Transparency and other goals | More disclosure can conflict with privacy, security or accuracy: publishing training data can expose personal data, revealing every safeguard can help attackers, and stronger privacy controls can make decisions harder to explain | Agree minimum targets for each goal with legal and business stakeholders instead of maximizing one |

The AWS Responsible AI Lens recommends meeting the minimum requirement for every release criterion rather than excelling at one and failing another.

## Tools for transparency

| Tool | What it gives you | Who writes it |
|---|---|---|
| Amazon SageMaker Model Cards | One place to document a model: intended uses, risk rating (unknown, low, medium or high), training details, evaluation results, considerations. Export to PDF; edits create new versions, an immutable record for audits | You, for your own models |
| AWS AI Service Cards | Intended use cases and limitations, responsible AI design choices and best practices for AWS AI services and models (for example Amazon Polly, Amazon Bedrock Guardrails, Amazon Nova models) | AWS |
| Amazon Bedrock Model Evaluation | Compares models on your own or built-in prompt datasets: automatic metrics such as accuracy, robustness and toxicity; a judge model scoring correctness, harmfulness or stereotyping; or human workers rating responses | Results from your evaluation jobs |
| Open models, data and licenses | Open-weight models can be inspected and tested in depth; documented training data shows where the knowledge came from; the license says what you may do with the model and its output | The model provider |

A model card documents **your** model. A service card documents an **AWS** service. Neither one tests the model on your data: that is the deployer's job, which is where evaluation comes in.

## Human-centered design for explainable AI

Explanations exist for people, so design them around the people who use and are affected by the system:

| Principle | In practice |
|---|---|
| Tell users they are dealing with AI | Say so in chatbots; add machine-readable provenance labels to generated images, audio and video |
| Show why a decision was made | The main factors and their weight, the sources behind an answer, how confident the system is |
| Help users judge when to trust the output | Say when to verify, escalate or override, at a level that matches the user's expertise |
| Collect feedback | Ratings and correction options that feed regular reviews, which then refine guardrails, prompts or training data |
| Keep humans in the loop for consequential decisions | Route low-confidence or high-impact outputs (credit, hiring, medical) to a reviewer, and give the reviewer the explanation and confidence |

The AWS Responsible AI Policy requires customers who use AWS AI services for consequential decisions (health, lending, hiring, legal or financial advice) to implement appropriate human oversight and testing.

Amazon Augmented AI (Amazon A2I) provides managed human review workflows for low-confidence predictions from Amazon Textract, Amazon Rekognition or custom models. It is now closed to new customers, so expect it in older material; the principle of human review stays the same.

## Exam traps

- **"Use a deep neural network because regulators require every decision to be explained."** Regulators need clear explanations; an interpretable model (or a documented post hoc explanation) answers that, not the most complex model.
- **"An AI Service Card documents our own fine-tuned model."** Service cards are written by AWS about AWS services. Document your model in a SageMaker Model Card.
- **"Model Cards measure accuracy."** A model card records evaluation results you produce. Measuring is an evaluation job.
- **"Transparency means publishing everything."** Disclosure is balanced against privacy and security.
- **"Explainability tools remove bias."** They show which features drive predictions; fixing bias needs data or model changes.
- **"Human review slows everything, so remove it."** For consequential decisions it is a requirement, and it can be limited to low-confidence cases.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "regulators require that each decision can be explained" | Interpretable model (linear, decision tree) or feature attributions |
| "which features influenced this prediction" | Feature attribution (SHAP), local explanation |
| "document intended use, risk rating and evaluation results" | SageMaker Model Cards |
| "intended use and limitations of an AWS AI service" | AWS AI Service Cards |
| "compare foundation models for toxicity or robustness" | Amazon Bedrock Model Evaluation |
| "users must know they are talking to AI" | Disclosure, a transparency principle |
| "reviewers check low-confidence predictions" | Human-in-the-loop review |

## Read more

- [Amazon SageMaker Model Cards](https://docs.aws.amazon.com/sagemaker/latest/dg/model-cards.html)
- [AWS AI Service Cards](https://aws.amazon.com/ai/responsible-ai/resources/)
- [Evaluate Amazon Bedrock resources](https://docs.aws.amazon.com/bedrock/latest/userguide/evaluation.html)
- [Machine learning model interpretability with AWS](https://docs.aws.amazon.com/prescriptive-guidance/latest/ml-model-interpretability/overview.html)
- [Responsible AI Lens: explainability mechanisms](https://docs.aws.amazon.com/wellarchitected/latest/responsible-ai-lens/raisp02-bp07.html)
- [AWS Responsible AI Policy](https://aws.amazon.com/ai/responsible-ai/policy/)
