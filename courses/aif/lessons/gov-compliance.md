---
id: gov-compliance
title: "Governance and compliance: AWS services, data governance and the Scoping Matrix"
domain: gov
competency: gov-compliance
order: 2
minutes: 10
---

## The idea

**Governance** is the set of policies, processes and records that keep an organization's use of AI within its own rules and the law. **Compliance** is being able to prove it to auditors and regulators. The exam does not ask you to write a governance framework. It asks which AWS service produces which piece of evidence, which data governance strategy fits a requirement, and how a framework such as the Generative AI Security Scoping Matrix sorts use cases.

Compliance is shared too. AWS proves that its infrastructure and services meet standards. You prove that **your** workload, data and processes do, and you are responsible for following the laws that apply to your use of AI, including AI-specific laws such as the EU AI Act.

## Which service answers which governance question

| Question | Service |
|---|---|
| Are our resources configured the way our rules require, and how did their configuration change over time? | AWS Config (rules and conformance packs) |
| Do the EC2 instances, container images or Lambda functions behind our AI application have software vulnerabilities or unintended network exposure? | Amazon Inspector |
| Where are AWS's own compliance reports (SOC, ISO, PCI) and agreements such as a HIPAA Business Associate Addendum? | AWS Artifact |
| Who did what, through which API call, and when? | AWS CloudTrail |
| Are we missing best practices for cost, security, fault tolerance, performance, service limits or operational excellence? | AWS Trusted Advisor |
| Metrics, logs, alarms and dashboards for the running application | Amazon CloudWatch |
| How does our workload compare with AWS best practices, including AI-specific lenses? | AWS Well-Architected Tool |

AWS holds an ISO/IEC 42001 certification for its AI management system (the international standard for managing AI responsibly), and customers download the certificate from AWS Artifact. Your organization is not certified by association: AWS's certificate can make your own certification easier, nothing more.

## Data governance strategies

| Strategy | What it means | AWS examples |
|---|---|---|
| Data lifecycle | Define how data is created, used, archived and deleted | Amazon S3 Lifecycle rules, Amazon S3 Glacier storage classes |
| Retention | Keep data as long as rules require, and no longer | S3 Lifecycle expiration, log group retention in CloudWatch Logs |
| Residency | Store and process data only in permitted locations | Choice of AWS Region; geographic cross-Region inference in Amazon Bedrock stays within a geography such as the US or EU, while global inference can use any commercial Region |
| Logging | Record access to data and AI interactions | CloudTrail, Bedrock model invocation logging |
| Monitoring and observation | Watch quality, usage and drift continuously and act on alerts | CloudWatch, regular reviews of evaluation results |
| Cataloging and access | Know what data exists and who may use it | AWS Glue Data Catalog, AWS Lake Formation |

Deletion deserves a thought before training. The only fully effective way to remove a person's data from a trained model is to remove it from the training set and train again. Data that may have to be deleted on request, or that changes often, is better supplied at inference time with retrieval augmented generation (RAG) than built into the model.

## Governance processes

| Process | What it looks like |
|---|---|
| Policies | Which AI uses are allowed, which data may go into which tool, who approves new use cases |
| Review cadence | Scheduled reviews of monitoring and evaluation results, and a new evaluation for every model or prompt change |
| Review strategies | Deeper review for higher-risk use cases, independent review of critical evaluations, a risk register |
| Transparency standards | Model cards, system cards, disclosure that AI is in use |
| Team training | Staff learn the policies, the risks and the tools before they build or use AI |
| Frameworks | Generative AI Security Scoping Matrix, AWS Well-Architected Responsible AI Lens, ISO/IEC 42001, NIST AI Risk Management Framework |

## The Generative AI Security Scoping Matrix

The matrix (the AWS page now also calls it the AI Security Scoping Matrix) sorts a use case into one of five scopes, from least to greatest ownership of the model and its data:

| Scope | You | Example |
|---|---|---|
| 1 Consumer app | Use a public generative AI service under its terms of service | An employee drafts ideas in a public chat website |
| 2 Enterprise app | Use a third-party business application with generative AI features, under an enterprise agreement | A scheduling application that drafts meeting agendas |
| 3 Pre-trained models | Build your own application on an existing foundation model through an API | A support chatbot with RAG on a model in Amazon Bedrock |
| 4 Fine-tuned models | Fine-tune an existing model with your data | A model fine-tuned on medical terminology to summarize patient records |
| 5 Self-trained models | Train a model from scratch on data you own or acquire | A video generation model built and licensed by the company |

It then names five security disciplines to apply across the scopes: governance and compliance, legal and privacy, risk management, controls, and resilience. In scopes 1 and 2 the focus is the provider's terms, how it may use your data, and keeping sensitive data out. From scope 3 upward you threat-model prompt injection and control access to data before it reaches the model. In scopes 4 and 5, a model is classified at the highest sensitivity of the data it was trained on.

## Exam traps

- **"AWS Artifact checks whether our application is compliant."** Artifact provides AWS's reports and agreements. Your compliance is your evidence.
- **"AWS Config shows who changed a setting."** Config records what the configuration was and is; the API call and its caller are in CloudTrail.
- **"Amazon Inspector finds PII in our training data."** Inspector finds software vulnerabilities. Sensitive data in S3 is Amazon Macie.
- **"Trusted Advisor enforces our own compliance rules."** Trusted Advisor gives AWS best-practice recommendations; custom configuration rules are AWS Config.
- **"Using RAG with a Bedrock model is scope 4."** No weights change, so it is scope 3. Fine-tuning makes it scope 4.
- **"Global cross-Region inference keeps data in the EU."** Only a geographic inference profile keeps processing within a geography.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "auditor asks for AWS's SOC 2 report" | AWS Artifact |
| "detect resources that drift from our configuration rules" | AWS Config |
| "scan container images for vulnerabilities" | Amazon Inspector |
| "who invoked the model and when" | AWS CloudTrail |
| "data must stay in the EU" | Region choice, geographic cross-Region inference |
| "delete records after seven years" | Retention, S3 Lifecycle |
| "employees use a public chatbot" | Scope 1 |
| "we fine-tuned a model on our data" | Scope 4 |

## Read more

- [What is AWS Artifact?](https://docs.aws.amazon.com/artifact/latest/ug/what-is-aws-artifact.html)
- [What is AWS Config?](https://docs.aws.amazon.com/config/latest/developerguide/WhatIsConfig.html)
- [What is Amazon Inspector?](https://docs.aws.amazon.com/inspector/latest/user/what-is-inspector.html)
- [AWS Trusted Advisor](https://docs.aws.amazon.com/awssupport/latest/user/trusted-advisor.html)
- [Generative AI Security Scoping Matrix](https://aws.amazon.com/ai/generative-ai/security/scoping-matrix/)
- [ISO/IEC 42001 at AWS](https://aws.amazon.com/compliance/iso-42001-faqs/)
