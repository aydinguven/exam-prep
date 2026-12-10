---
id: ml-usecases
title: "When AI fits: use cases, techniques, and traditional ML or foundation models"
domain: ml
competency: ml-usecases
order: 2
minutes: 14
---

## The idea

Machine learning (ML) is worth its cost when three things are true: there is a pattern in data that is too complex or changes too often to write as rules, enough good data exists to learn it, and a **probable** answer is acceptable. A model never guarantees a result; it gives the most likely one.

When those hold, AI adds value in three ways:

| Value | What it means | Example |
|---|---|---|
| Assist human decisions | The model scores or ranks, a person decides | A loan officer sees a risk score next to each application |
| Scale | The model does a task across volumes no team could handle | Screening every product review in 40 languages |
| Automation | The model replaces a manual, repetitive step | Extracting fields from invoices instead of typing them |

The exam asks the reverse question just as often: when is AI the **wrong** choice?

## When AI/ML is not the answer

| Situation | Why ML does not fit | Better choice |
|---|---|---|
| A specific, exact outcome is required | A model predicts; it can be wrong in a way nobody can foresee | Deterministic code: tax calculation, interest, invoice totals |
| Simple rules already cover the cases | A model adds cost, data work and uncertainty for no gain | If/then logic or a lookup table |
| Too little or poor-quality data | The model cannot learn a reliable pattern | Collect and label data first, or use a pre-trained managed service |
| Cost exceeds the benefit | Building, running and monitoring a model costs more than the value it creates | A cost-benefit analysis before the project, then a manual or rule-based process |
| Every decision must be fully traceable | Some models, especially large ones, cannot show why they decided | Rules or an interpretable model (see the last section) |
| Success cannot be measured | Nobody can tell whether the model helps | Define the business metric first |

The AWS Well-Architected Machine Learning Lens makes "is ML the appropriate approach?" the first question of the first lifecycle phase, together with checking that enough relevant, high-quality data exists.

## Choosing the technique

Match the business question to the shape of the answer.

| Business question | Technique | Shape of the answer |
|---|---|---|
| "How much?" "How many?" | **Regression** | A number on a continuous scale: price, delivery time, yearly spend |
| "Which category?" "Yes or no?" | **Classification** | A label: spam or not (binary), product type (multiclass) |
| "Which customers are alike?" with no categories given | **Clustering** | Groups found in unlabeled data |
| "Is this unusual?" | **Anomaly detection** | A flag or score for records that do not fit the normal pattern: a strange sensor reading, an unusual login |
| "What will demand be next month?" | **Forecasting** (time series) | Future values from past values in time order |
| "What will this user like?" | **Recommendation** | A ranked list of items per user |

Regression and classification are supervised: they need historical records with the known answer. Clustering and anomaly detection usually work without labels. Amazon SageMaker Canvas, the no-code ML tool, uses business names for the same ideas: **numeric prediction** is regression, **categorical prediction** is classification (2 categories or 3+ categories), plus time series forecasting, image prediction and text prediction.

Watch the word "probability". "Predict whether a customer will churn" is classification, even though the model outputs a probability between 0 and 1. "Predict how many days until a customer churns" is regression.

## Real-world applications

| Application | What the model does | AWS example |
|---|---|---|
| Computer vision | Finds objects, faces, text or unsafe content in images and video | Amazon Rekognition |
| Natural language processing (NLP) | Sentiment, entities, key phrases, document classification | Amazon Comprehend |
| Speech recognition | Turns speech into text | Amazon Transcribe |
| Recommendation | Personalized items, "customers who viewed X also viewed" | Amazon Personalize |
| Fraud detection | Classification of transactions as fraud or not, or anomaly detection when labeled fraud cases are rare | A custom model in Amazon SageMaker AI. Amazon Fraud Detector closed to new customers on November 7, 2025 |
| Forecasting | Demand, sales or capacity over time | Time series forecasting in SageMaker Canvas. Amazon Forecast is no longer available to new customers |
| Knowledge bases | Answers questions from company documents, with retrieval augmented generation (RAG) | Amazon Bedrock Knowledge Bases |
| Agentic AI | Carries out multi-step tasks by calling tools and APIs | Agents built and run with Amazon Bedrock AgentCore |

The next lesson covers the managed services one by one.

## Traditional ML or a foundation model?

A foundation model (FM) is a large model pre-trained on broad data that handles many tasks out of the box. A traditional ML model is trained for one narrow task, often on tabular data. Neither is better in general; the constraints in the scenario decide.

| Constraint in the scenario | Points to | Why |
|---|---|---|
| A regulator or auditor must see why each decision was made (credit, insurance, hiring) | Traditional, interpretable model (linear model, decision tree) | Its logic can be inspected and explained; an FM's reasoning cannot be fully traced |
| The same input must always give the same output | Traditional model or rules | FM output is nondeterministic and can contain hallucinations |
| Very low latency, high volume, low cost per prediction, or small edge hardware | Traditional model | A small model is cheaper and faster than a large FM per request |
| Prediction from structured, tabular data with labeled history | Traditional model | Regression and classification on tables are what these models do best |
| Unstructured input (free text, images), or many different language tasks | FM | Pre-trained on broad data; no task-specific model to build |
| Content must be generated: drafts, summaries, conversations | FM | Traditional models predict labels and numbers; they do not generate content |
| Little or no labeled data for the task | FM with prompting, or a pre-trained managed service | Works from instructions and a few examples |

## Exam traps

- **AI for an exact calculation.** If the outcome must be correct every time and follows known rules, write code. A model's answer is a prediction.
- **Classification when the answer is a number.** Price, quantity and duration are regression, whatever the industry.
- **Clustering when the categories are already known.** Known labels mean classification; clustering discovers groups nobody defined.
- **An FM for every problem.** For a tabular prediction that must be explained to a regulator, a traditional interpretable model is the safer answer.
- **A custom model when a managed service already does the task.** Reading invoices, transcribing calls or detecting sentiment needs no ML team.
- **Amazon Fraud Detector or Amazon Forecast for a new project.** Both are closed to new customers; older study material still names them.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "the result must be exactly the same every time", "calculated by a formula" | Not ML: deterministic code |
| "rules already cover all cases" | Not ML |
| "predict the price", "estimate how many" | Regression |
| "approve or reject", "assign a category" | Classification |
| "group customers, no predefined segments" | Clustering |
| "flag unusual transactions, few labeled examples" | Anomaly detection |
| "predict next quarter's sales from past sales" | Forecasting |
| "regulators require an explanation of each decision" | Traditional, interpretable ML model |
| "summarize", "draft", "answer questions in natural language" | Foundation model |

## Read more

- [Business goal identification (Machine Learning Lens)](https://docs.aws.amazon.com/wellarchitected/latest/machine-learning-lens/business-goal-identification.html)
- [How custom models work in SageMaker Canvas](https://docs.aws.amazon.com/sagemaker/latest/dg/canvas-build-model.html)
- [Built-in algorithms and pretrained models in SageMaker AI](https://docs.aws.amazon.com/sagemaker/latest/dg/algos.html)
- [What are foundation models?](https://aws.amazon.com/what-is/foundation-models/)
- [Amazon Bedrock Knowledge Bases](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base.html)
