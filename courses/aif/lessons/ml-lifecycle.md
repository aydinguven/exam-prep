---
id: ml-lifecycle
title: "The ML lifecycle: pipeline, SageMaker AI, MLOps and model metrics"
domain: ml
competency: ml-lifecycle
order: 4
minutes: 16
---

## The idea

A model is not finished when training ends. The world changes, the data drifts and accuracy drops, so an ML project is a **cycle**. The AWS Well-Architected Machine Learning Lens names the phases:

| Phase | Question it answers |
|---|---|
| Business goal | What problem, what value, how will we measure success? |
| ML problem framing | What do we predict (the label), and which metric matters? |
| Data processing | Collect, clean and label data, then **feature engineering**: create, transform and select the input variables |
| Model development | Train, tune and **evaluate** against held-out data |
| Deployment | Serve predictions (inference) to applications |
| Monitoring | Is the model still accurate? If not, go back and retrain |

The phases loop: monitoring sends you back to data and training, and a poor evaluation sends you back to framing.

## Amazon SageMaker AI features by stage

Amazon SageMaker AI (renamed from Amazon SageMaker in December 2024) is the AWS service to build, train and deploy your own models. Several features were renamed or folded together, and some no longer accept new customers.

| Stage | Feature | What it is for |
|---|---|---|
| Labeling | SageMaker Ground Truth | Human workers label training data. **No longer open to new customers** |
| Data preparation | Data Wrangler | Import, clean, transform and visualize data with little or no code. Now part of **SageMaker Canvas** |
| Features | SageMaker Feature Store | Store, share and reuse features for training and inference, which keeps them consistent (less training-serving skew) |
| Training without code | **SageMaker Canvas** | Business analysts build models with a visual interface; Canvas tries up to 250 models and picks the best. The Autopilot (AutoML) interface moved into Canvas |
| Pre-trained models | SageMaker JumpStart | Catalog of pre-trained, open-source models and solution templates to deploy or fine-tune |
| Training with code | Training jobs, built-in algorithms | Managed training on the compute you choose |
| Experiments | Managed MLflow | Track and compare training runs, parameters and metrics (the older SageMaker Experiments works only in Studio Classic) |
| Versions and approval | SageMaker Model Registry | Catalog model versions, record metrics, set approval status, deploy through CI/CD |
| Automation | SageMaker Pipelines | Orchestrate the steps (process, train, evaluate, register, deploy) as one repeatable workflow |
| Deployment | Endpoints and batch transform | Real-time, serverless, asynchronous and batch inference (see the first lesson of this domain) |
| Monitoring | SageMaker Model Monitor | Detects data and model quality drift on endpoints and alerts. **No longer open to new customers**: AWS now points to Amazon CloudWatch with open-source monitoring solutions |

Other AWS services the exam ties to the pipeline: **Amazon Bedrock** gives managed API access to foundation models, **Amazon Quick** (AWS Quick in the newest documentation, grown out of Amazon QuickSight) builds dashboards and AI-powered analysis for business users, and **Kiro** is an AI-powered development environment for writing the application code.

## Where models come from and how they run

| Source of the model | Effort | Example |
|---|---|---|
| Managed AI service | None: call an API | Amazon Comprehend, Amazon Rekognition |
| Pre-trained FM through a managed API | Prompting, maybe fine-tuning | Amazon Bedrock |
| Pre-trained open model you host | Deploy, maybe fine-tune | SageMaker JumpStart |
| Custom model trained on your data | Data, training, tuning, hosting | SageMaker AI training jobs or Canvas |

To use a model in production, choose between two patterns:

| | Managed API service | Self-hosted endpoint |
|---|---|---|
| Examples | Amazon Bedrock, managed AI services | A SageMaker AI endpoint, or containers on Amazon EC2 or Amazon EKS |
| You manage | Only your calls and data | Instances, scaling, model versions, patching |
| Pricing | Usually per request or per token | For the compute you provision |
| Choose when | Fastest start, least operations | You need your own or fine-tuned model, full control, or network isolation |

## MLOps

ML operations (MLOps) applies DevOps habits to ML so that models reach production and stay good there.

| Concept | Meaning |
|---|---|
| Experimentation | Track every training run with its data, parameters and metrics, so the best one can be found and reproduced |
| Repeatable processes | The same pipeline rebuilds the model every time; no manual notebook steps |
| Scalable systems | Training and inference scale with data volume and traffic |
| Technical debt | Hidden cost of shortcuts: manual steps, undocumented models, glue code, unversioned data |
| Production readiness | Tested, approved, versioned, monitored, with a way to roll back |
| Model monitoring | Watch input data and prediction quality for **drift**: production data that no longer looks like the training data |
| Model retraining | Retrain on fresh data on a schedule or when monitoring detects drift, then redeploy through the pipeline |

## Model metrics and business metrics

Classification metrics compare predictions with the true labels:

| Metric | Plain meaning | Matters most when |
|---|---|---|
| Accuracy | Share of all predictions that were right | Classes are balanced. Misleading when one class is rare |
| Precision | Of the items the model flagged, how many were right | A false alarm is costly (blocking a good customer) |
| Recall | Of the items that really were positive, how many the model found | A miss is costly (an undetected fraud or disease) |
| F1 score | Balance of precision and recall in one number | Both matter and the classes are imbalanced |
| AUC | How well the model separates the classes across all thresholds: 1 is perfect, 0.5 is no better than random | Comparing models independently of one threshold |

For regression, **mean absolute error (MAE)** and **root mean squared error (RMSE)** measure how far predictions are from the true values; lower is better.

A model can score well and still fail the business. **Business metrics** decide: cost per user or per prediction, development and running cost, customer feedback and satisfaction, and **return on investment (ROI)**, the value gained against the total cost.

## Exam traps

- **Accuracy on imbalanced data.** If 1% of transactions are fraud, a model that flags nothing is 99% accurate and useless. Use recall, precision or F1.
- **Precision when misses are the danger.** "Must catch as many cases as possible" is recall.
- **Training once and forgetting.** Production data drifts; plan monitoring and retraining.
- **A self-hosted endpoint for the LEAST operational overhead.** A managed API service has nothing to run.
- **Ground Truth, Model Monitor or the Autopilot interface for new projects.** The first two are closed to new customers; Autopilot's interface now lives in Canvas.
- **Pipelines vs Model Registry.** Pipelines automates the steps; Model Registry stores versions and their approval status.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "business analysts, no code, build a model" | SageMaker Canvas |
| "reuse the same features in training and inference across teams" | SageMaker Feature Store |
| "deploy a pre-trained open-source model quickly" | SageMaker JumpStart |
| "approve model versions before production" | SageMaker Model Registry |
| "automate the steps so the model can be rebuilt" | SageMaker Pipelines |
| "accuracy drops months after launch" | Drift: monitor and retrain |
| "catch every fraudulent transaction" | Recall |
| "few false alarms" | Precision |
| "is the project worth its cost?" | ROI and cost per user |

## Read more

- [Well-Architected machine learning lifecycle](https://docs.aws.amazon.com/wellarchitected/latest/machine-learning-lens/machine-learning-lifecycle.html)
- [Amazon SageMaker Canvas](https://docs.aws.amazon.com/sagemaker/latest/dg/canvas.html)
- [SageMaker Pipelines](https://docs.aws.amazon.com/sagemaker/latest/dg/pipelines.html)
- [Model Registry](https://docs.aws.amazon.com/sagemaker/latest/dg/model-registry.html)
- [Metrics and validation (Autopilot)](https://docs.aws.amazon.com/sagemaker/latest/dg/autopilot-metrics-validation.html)
