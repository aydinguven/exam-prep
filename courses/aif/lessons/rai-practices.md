---
id: rai-practices
title: "Responsible AI: dimensions, bias, datasets, legal risks and Guardrails"
domain: rai
competency: rai-practices
order: 1
minutes: 10
---

## The idea

An AI system can be accurate on average and still treat one group unfairly, invent facts, leak personal data or produce harmful text. **Responsible AI** means finding and reducing these risks across the whole lifecycle: data, model choice, application and operation.

AWS describes responsible AI with a set of core dimensions that it updates as the technology changes:

| Dimension | The question it asks |
|---|---|
| Fairness | Does the system affect different groups of stakeholders differently? |
| Explainability | Can people understand and evaluate the outputs? |
| Privacy and security | Are data and models obtained, used and protected appropriately? |
| Safety | Are harmful output and misuse prevented? |
| Controllability | Are there mechanisms to monitor and steer the system's behavior? |
| Veracity and robustness | Are outputs correct, even with unexpected or adversarial inputs? |
| Governance | Are best practices built into the AI supply chain, for providers and deployers? |
| Transparency | Can stakeholders make informed choices about how they engage with the system? |

The exam guide adds **inclusivity**: the system serves the full range of people who use it.

## Amazon Bedrock Guardrails

Amazon Bedrock Guardrails turns responsible AI policies into checks. A guardrail evaluates user inputs and model responses against the policies you configure, blocks or masks what violates them, and returns a message you define.

| Policy | What it does | Typical requirement |
|---|---|---|
| Content filters | Detect harmful text or image content in the categories Hate, Insults, Sexual, Violence and Misconduct, with a strength per category | "Block toxic or violent replies" |
| Prompt attack (a content filter category) | Detects jailbreaks, prompt injection and prompt leakage | "Users try to make the bot ignore its instructions" |
| Denied topics | Topics you describe in plain language that the application must avoid | "Never give investment advice" |
| Word filters | Exact words and phrases to block, plus a ready-made profanity list | "Never mention competitor names" |
| Sensitive information filters | Detect personally identifiable information (PII) such as addresses or Social Security numbers, or your own regular expressions, and block or mask them | "Redact customer PII from call summaries" |
| Contextual grounding checks | Score each response for grounding (supported by the source) and relevance (answers the query), and block it below your threshold | "Catch hallucinations in a RAG application" |
| Automated Reasoning checks | Validate a response against logical rules you define and explain why it is valid or not | "Answers must follow our leave policy rules" |

One guardrail can serve many models: attach it to Bedrock inference calls, or call the ApplyGuardrail API to check text from a model hosted elsewhere. It filters at inference time and does not retrain the model.

## Datasets, bias and variance

Most unfairness starts in the data. The exam describes good training data with these words:

| Characteristic | Meaning | Without it |
|---|---|---|
| Diverse and inclusive | Covers the full range of people, languages and situations the model will meet | Fails for those left out |
| Balanced | Groups and outcome classes appear in reasonable proportions | The model favors the larger group |
| Representative | Matches the population the model will serve in production | Good test scores, poor real results |
| Curated | Sources are chosen and checked, labels are accurate | Errors and past prejudice are learned as truth |

Bias and variance also have their machine learning meaning, about how well a model fits:

| | Underfitting | Overfitting |
|---|---|---|
| Also called | High bias | High variance |
| Symptom | Poor on training data and on new data | Very good on training data, poor on new data |
| Typical fixes | More capable model, more relevant features, longer training | More varied data, fewer features, regularization, early stopping |

Both hurt demographic groups: a model that saw few examples of a group fits it badly, while overall accuracy still looks good.

## Detecting and monitoring bias

| Method | What it shows |
|---|---|
| Subgroup analysis | Accuracy, error rates and outcomes measured separately per group (age band, region, language), not only overall |
| Label quality analysis | Whether human labels are accurate and consistent |
| Human audits | People review sampled outputs for fairness and truthfulness |
| Pre-training bias metrics | Imbalance in the data before training, such as one group being underrepresented |
| Post-training bias metrics | Differences in the model's predictions across groups, such as approval rates |
| Ongoing monitoring | The same checks repeated on live data |

Older material relies on Amazon SageMaker Clarify (bias metrics and feature attributions) and Amazon SageMaker Model Monitor (bias drift). Both are now closed to new customers; the current exam guide names the techniques above. For foundation models, Amazon Bedrock Model Evaluation includes responsible AI metrics such as toxicity, robustness, harmfulness, stereotyping and refusal.

## Responsible model selection and legal risks

Choosing a model responsibly includes its environmental cost. The Well-Architected Generative AI Lens says: check whether generative AI is needed at all (a search can be enough), choose a right-sized model, prefer efficient customization over training from scratch, and use serverless or auto scaling so compute is not left idle.

| Legal risk | Example | Reduce it with |
|---|---|---|
| Intellectual property infringement claims | Output reproduces protected text, code or images | Check licenses and provider terms, review output |
| Biased model outputs | Recommendations that disadvantage a protected group | Balanced data, subgroup analysis, human review |
| Hallucinations | A confident false statement given to a customer as fact | Grounding with RAG, contextual grounding checks |
| End-user risk | A user acts on harmful or wrong advice | Denied topics, human review of high-impact decisions |
| Loss of customer trust | A public incident with offensive output | Guardrails, transparency, monitoring |

## Exam traps

- **"Use Guardrails to remove bias from the training data."** Guardrails act on inputs and outputs at inference. Biased data is fixed by collecting and curating better data.
- **"High overall accuracy shows the model is fair."** Only subgroup analysis shows whether one group gets worse results.
- **"A word filter blocks the topic of medical advice."** Word filters match exact words. A subject described in plain language is a denied topic.
- **"A content filter redacts PII."** Masking PII is the sensitive information filter.
- **"Fine-tune the model to stop hallucinations."** Grounding (RAG plus contextual grounding checks) addresses made-up answers.
- **"Add more training data to fix underfitting."** Underfitting needs a more capable model or better features. More varied data helps overfitting.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "block harmful, toxic or violent content" | Guardrails content filters |
| "users try to override the system prompt" | Prompt attack filter |
| "must never discuss topic X" | Denied topics |
| "mask names, addresses, account numbers" | Sensitive information filter |
| "responses not supported by the retrieved documents" | Contextual grounding check |
| "accurate overall, worse for one region or age group" | Subgroup analysis, unbalanced or unrepresentative data |
| "great on training data, poor on new data" | Overfitting (high variance) |

## Read more

- [Amazon Bedrock Guardrails](https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails.html)
- [Contextual grounding checks](https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails-contextual-grounding-check.html)
- [Measure fairness across stakeholder groups](https://docs.aws.amazon.com/wellarchitected/latest/responsible-ai-lens/rairc03-bp02.html)
- [Responsible AI Lens](https://docs.aws.amazon.com/wellarchitected/latest/responsible-ai-lens/responsible-ai-lens.html)
- [Generative AI Lens: sustainability](https://docs.aws.amazon.com/wellarchitected/latest/generative-ai-lens/sustainability.html)
- [Responsible AI at AWS](https://aws.amazon.com/ai/responsible-ai/)
