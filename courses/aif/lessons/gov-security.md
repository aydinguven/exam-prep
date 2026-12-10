---
id: gov-security
title: "Securing AI systems: IAM, encryption, private access, prompt injection, leakage and grounding"
domain: gov
competency: gov-security
order: 1
minutes: 10
---

## The idea

An AI application is still an application: the usual controls (identity, encryption, network isolation, logging) apply to models, training data, prompts and responses. On top of them come threats that only AI systems have: instructions hidden in input, poisoned data, confidential data leaking through answers, and confident answers that are simply wrong.

Security is shared. AWS secures the infrastructure and the managed services. In Amazon Bedrock, each model provider's software runs in deployment accounts that the provider cannot access, so providers never see your prompts or completions. **Your content is not used to improve the base models and is not shared with any model providers**, and a model you fine-tune is a private copy. Data is encrypted in transit and at rest. You remain responsible for who can call which model, which data you send, how you configure keys, networks and guardrails, and what your application does with the output.

## Controls and the AWS service for each

| Requirement | Control |
|---|---|
| Only certain roles may invoke certain models or read training data | AWS Identity and Access Management (IAM) roles and policies with least privilege |
| Every model call must use the approved guardrail | IAM policy with the `bedrock:GuardrailIdentifier` condition key, which denies requests without that guardrail |
| Encrypt data at rest with keys the company controls | AWS Key Management Service (AWS KMS) customer managed keys for training data, custom models and knowledge bases |
| Encrypt data in transit | TLS (Bedrock requires TLS 1.2 and recommends 1.3) |
| Traffic must not cross the public internet | Interface VPC endpoints powered by AWS PrivateLink, for Amazon Bedrock and for the Amazon SageMaker AI API and Runtime |
| Find PII in training data stored in Amazon S3 | Amazon Macie |
| Keep API keys and database passwords out of code | AWS Secrets Manager |
| An agent needs its own identity and access to third-party services on behalf of users | Amazon Bedrock AgentCore Identity: workload identities for agents, a token vault for OAuth tokens and API keys, OAuth 2.0 flows |
| Limit which tools an agent may call, with which parameters | Policy in Amazon Bedrock AgentCore: deterministic policies, written in Cedar or natural language, enforced at the AgentCore Gateway outside the agent's code |
| Block harmful content, PII and prompt attacks in inputs and outputs | Amazon Bedrock Guardrails |

## AI-specific threats

| Threat | What happens | Defenses |
|---|---|---|
| Prompt injection and jailbreaks | Input tells the model to ignore its instructions; indirect injection hides instructions in a document or web page the model reads | Guardrails prompt attack filter, treat retrieved content as untrusted, give agents least-privilege tools |
| Data poisoning | Manipulated records are added to training data or a knowledge base to change behavior | Restrict write access, validate sources, track data integrity and lineage |
| Data leakage | Personal or confidential data appears in a response | Keep sensitive data out of training, filter retrieved data by user permissions, sensitive information filters |
| Model inversion | Repeated queries are used to reconstruct training data | Keep sensitive data out of training, limit and monitor access |
| Toxicity | Offensive or harmful output | Guardrails content filters, output review |

A foundation model has no access control for the data it was trained on or the data in its prompt. Apply permissions **before** data reaches the model: retrieve only the documents the current user may see. Do not train or fine-tune on data that some users must not see.

## Secure data engineering and provenance

| Practice | Meaning | AWS examples |
|---|---|---|
| Assess data quality | Rules for completeness and validity checked before training | AWS Glue Data Quality |
| Privacy-enhancing techniques | Masking, anonymization or removal of personal data | AWS Glue DataBrew PII masking, Guardrails sensitive information filters |
| Data access control | Least privilege on datasets, down to columns and rows | IAM, AWS Lake Formation |
| Data integrity | Data cannot change unnoticed | S3 versioning, restricted write access, KMS |
| Data lineage | Record where data came from and every step that transformed it | SageMaker ML Lineage Tracking |
| Data cataloging | A searchable inventory of datasets and their metadata | AWS Glue Data Catalog |
| Model documentation | Training data, intended use and evaluation per model | Amazon SageMaker Model Cards |

**Source citation** applies the same idea to answers: an Amazon Bedrock knowledge base can return citations to the documents each answer used, so users and auditors can check it.

## Logging, hallucinations and output validation

| Need | Use |
|---|---|
| Who called which Bedrock API, when and from where | AWS CloudTrail (calls such as InvokeModel and Converse are management events) |
| The full prompts and responses of every model call | Bedrock model invocation logging to Amazon CloudWatch Logs or Amazon S3; off by default |
| Metrics and alarms on usage and errors | Amazon CloudWatch |

Invocation logs hold prompts and responses in plain text, including content a guardrail blocked, so protect them like the data itself.

To detect and reduce hallucinations:

- **RAG grounding**: answer from retrieved company documents and return citations.
- **Contextual grounding checks**: score each response for grounding and relevance and block it below a threshold.
- **Automated Reasoning checks**: validate answers against rules you define.
- **Output validation**: check format, ranges and business rules in code before anything is shown or acted on.
- **Confidence scoring**: send low-confidence answers to a person instead of the user.

## Exam traps

- **"Encrypt the model to stop prompt injection."** Encryption protects stored and moving data; injection is stopped by input filtering, least privilege and validation.
- **"Bedrock uses our prompts to improve the base models."** It does not, and providers have no access to them.
- **"Rely on the system prompt to keep users from seeing other users' data."** The model enforces no permissions; filter data before it reaches the prompt.
- **"Use CloudTrail to see what the model answered."** CloudTrail records API calls; prompts and responses need model invocation logging.
- **"Macie removes PII from model responses."** Macie finds sensitive data in S3. Masking in responses is a Guardrails sensitive information filter.
- **"TLS makes the connection private."** TLS encrypts traffic to the public endpoint. A VPC interface endpoint (PrivateLink) keeps it off the internet.

## How the exam asks it

| Phrase in the scenario | Points to |
|---|---|
| "must not traverse the internet" | VPC interface endpoint (AWS PrivateLink) |
| "keys managed by the company" | AWS KMS customer managed key |
| "find PII in S3 before training" | Amazon Macie |
| "ignore previous instructions" | Prompt injection, Guardrails prompt attack filter |
| "agent calls tools on behalf of users" | AgentCore Identity |
| "agent may only refund under 100 dollars" | Policy in AgentCore |
| "record every prompt and response" | Model invocation logging |
| "show which documents the answer came from" | Source citation from a knowledge base |

## Read more

- [Data protection in Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/data-protection.html)
- [Amazon Bedrock and AWS PrivateLink](https://docs.aws.amazon.com/bedrock/latest/userguide/usingVPC.html)
- [Model invocation logging](https://docs.aws.amazon.com/bedrock/latest/userguide/model-invocation-logging.html)
- [Amazon Bedrock AgentCore Identity](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/identity.html)
- [Policy in Amazon Bedrock AgentCore](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/policy.html)
- [What is Amazon Macie?](https://docs.aws.amazon.com/macie/latest/user/what-is-macie.html)
