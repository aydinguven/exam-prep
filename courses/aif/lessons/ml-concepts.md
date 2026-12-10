---
id: ml-concepts
title: "AI, ML, deep learning, GenAI and agentic AI: terms, learning types, data and inference"
domain: ml
competency: ml-concepts
order: 1
minutes: 15
---

## The idea

The exam uses a small vocabulary very precisely. Most of it fits in one picture: circles inside circles.

| Term | What it is |
|---|---|
| Artificial intelligence (AI) | The whole field: software that does things we associate with human intelligence, such as seeing, understanding language or deciding |
| Machine learning (ML) | A part of AI where the system learns patterns from example data instead of following rules a person wrote, such as a churn model trained on past customers |
| Deep learning | A part of ML that uses neural networks with many layers. It handles images, audio and free text well, and needs a lot of data and compute |
| Generative AI (GenAI) | Deep learning models that create new content (text, images, audio, code) instead of only predicting a label or a number |
| Agentic AI | Systems that pursue a goal with some autonomy: they plan steps, call tools and APIs, look at the results and adapt. A foundation model usually does the reasoning |

Agentic AI is not a smaller circle but a way of building systems on top of GenAI models. GenAI is not "better ML": it does a different job.

## The vocabulary

| Term | Plain meaning |
|---|---|
| Algorithm | The learning procedure, the recipe (linear regression, XGBoost, k-means) |
| Model | What the algorithm produces after training: the learned patterns, saved as an artifact you can deploy |
| Training | Feeding example data to an algorithm so that it learns patterns. Expensive, done now and then |
| Inference | Using the trained model on new data to get a prediction or output, every time the model is used |
| Feature | An input column the model uses (age, monthly spend) |
| Label (target) | The answer the model should learn to predict (churned: yes or no) |
| Neural network | Layers of connected nodes whose weights are adjusted during training. Deep learning means many hidden layers |
| Computer vision | AI that interprets images and video: classify, detect objects, read text in images |
| Natural language processing (NLP) | AI that works with human language: sentiment, entities, translation, summarization |
| Large language model (LLM) | A very large neural network trained on huge amounts of text to understand and generate language. It is one kind of foundation model (FM): a large model pre-trained on broad data and adapted to many tasks |
| Fit | How well the model has learned. **Overfitting**: excellent on training data, poor on new data, because it memorized instead of generalizing. **Underfitting**: poor even on training data, because the model is too simple or the features too weak |
| Bias | A systematic skew. In data or outputs, it means results that are unfair to some group. In model fit, high bias means the model is too simple (underfitting); high variance goes with overfitting |
| Fairness | Whether a model's outcomes are equitable across groups such as age or gender. The responsible AI lesson covers how to measure it |

## Learning types

| Type | Data it learns from | Typical tasks |
|---|---|---|
| Supervised | Labeled examples: inputs with the correct answer | Classification (spam or not), regression (house price) |
| Unsupervised | Unlabeled data; the algorithm finds structure on its own | Clustering customers into segments, anomaly detection, reducing the number of features |
| Reinforcement learning | No dataset of answers. An agent takes actions in an environment and gets rewards or penalties, learning by trial and error which actions pay off over time | Robot control, game playing, optimizing a sequence of decisions |
| Semi-supervised | A small labeled set plus a large unlabeled set. The partly trained model labels the rest (pseudo-labeling) | Classifying documents when labeling all of them is too slow |
| Self-supervised | Unlabeled data where the model creates its own labels from the input, for example by predicting the next word | Pre-training foundation models |

## Types of data

| Data type | What it looks like | Typical use |
|---|---|---|
| Tabular | Rows and columns, like a spreadsheet or a database table | Churn, credit risk, price prediction |
| Time series | Values recorded in time order, where the order matters | Demand forecasting, sensor readings |
| Image | Pixels: photos, scans, video frames | Computer vision |
| Text | Documents, reviews, chat messages | NLP and LLMs |

**Structured** data fits a fixed schema (tables) and suits traditional ML. **Unstructured** data (text, images, audio, video) has no fixed schema and suits deep learning and FMs. **Labeled** data carries the answer; labeling is often the most expensive part of a supervised project, so "lots of data but no labels" points to unsupervised or self-supervised methods, or to a labeling effort first.

## Inference options in Amazon SageMaker AI

Amazon SageMaker AI serves a trained model in four ways. Traffic pattern and payload decide which.

| Option | When it fits | Limits from the documentation |
|---|---|---|
| Real-time inference | Steady traffic that needs low latency answers, one request at a time (a fraud check during checkout). A persistent endpoint on instances you choose | Payload up to 25 MB, processing up to 60 seconds (8 minutes for streaming responses) |
| Serverless inference | Intermittent or unpredictable traffic with idle periods. No instances to manage, you pay only while requests run, and the endpoint can have cold starts | Payload up to 4 MB, processing up to 60 seconds, no GPUs |
| Asynchronous inference | Large payloads or long processing (large documents, high-resolution images). Requests are queued and the result is written to Amazon S3; the endpoint can scale down to zero when the queue is empty | Payload up to 1 GB, processing up to one hour |
| Batch transform | Offline predictions over a whole dataset that is available up front (score every customer overnight). No persistent endpoint | Datasets of gigabytes, jobs that run for days |

Rule of thumb: a user waiting for the answer means real-time, or serverless if traffic is spiky and a cold start is acceptable. Big or slow requests mean asynchronous. A whole dataset with nobody waiting means batch transform.

## Exam traps

- **Calling every AI system "GenAI".** A churn model that outputs yes or no is traditional ML. GenAI creates new content.
- **Treating high training accuracy as success.** With poor results on new data it is overfitting. More varied data or a simpler model helps; more training on the same data does not.
- **Supervised learning when the scenario says "no labels".** Grouping unlabeled records is clustering, an unsupervised task.
- **Reinforcement learning for any feedback.** It needs an agent, actions and a reward signal.
- **Real-time endpoints for a nightly scoring job.** An always-on endpoint costs money while idle. Batch transform fits a dataset scored once.
- **Serverless inference for large payloads, GPU models or long jobs.** It stops at 4 MB and 60 seconds and has no GPUs. Asynchronous inference handles payloads up to 1 GB and up to one hour.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "learns from historical examples with known outcomes" | Supervised learning |
| "group customers, no predefined categories" | Unsupervised learning (clustering) |
| "learns by trial and error to maximize a reward" | Reinforcement learning |
| "performs well in testing on training data, poorly in production" | Overfitting |
| "plans steps and calls APIs to complete a goal" | Agentic AI |
| "predictions for millions of records once a night" | Batch transform |
| "unpredictable traffic, idle for hours, minimize cost" | Serverless inference |
| "payloads of hundreds of MB, results can arrive later" | Asynchronous inference |

## Read more

- [What is machine learning?](https://aws.amazon.com/what-is/machine-learning/)
- [What's the difference between supervised and unsupervised learning?](https://aws.amazon.com/compare/the-difference-between-machine-learning-supervised-and-unsupervised/)
- [What is agentic AI?](https://aws.amazon.com/what-is/agentic-ai/)
- [Model fit: underfitting vs. overfitting](https://docs.aws.amazon.com/machine-learning/latest/dg/model-fit-underfitting-vs-overfitting.html)
- [Inference options in Amazon SageMaker AI](https://docs.aws.amazon.com/sagemaker/latest/dg/deploy-model-options.html)
