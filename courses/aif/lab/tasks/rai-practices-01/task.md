---
id: rai-practices-01
title: A guardrail for a customer support assistant
domain: rai
competency: rai-practices
host: aws
minutes: 20
difficulty: 2
kind: build
cost: "Free unless you test it: a guardrail costs nothing while it exists, and Amazon Bedrock charges per text unit each time a guardrail evaluates text. A few test prompts in the console cost a fraction of a cent."
docs:
  - label: Detect and filter harmful content by using Amazon Bedrock Guardrails
    url: https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails.html
  - label: Create your guardrail
    url: https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails-components.html
---

## Task

A bank is putting a generative AI assistant on its support site. Before launch, the risk team asks for a guardrail. Create the guardrail **`examprep-support`** in your lab Region:

1. **Content filters** for **hate, insults, sexual content and violence** at **high** strength, for prompts and for responses.
2. A **denied topic** named **`Investment advice`**, for recommendations about stocks, funds or other investments, so the assistant never gives financial advice.
3. **Email addresses and phone numbers** in prompts and responses are **masked** (anonymized), not blocked.
4. A **version** of the guardrail is published, so the application can use a fixed version instead of the working draft.

Choose any messages for blocked prompts and responses.

## Hints

### Hint

Amazon Bedrock console, *Guardrails*, *Create guardrail*. Content filters, denied topics and sensitive information filters are separate steps of the wizard. Under *PII types*, choose *Email* and *Phone* with the action *Mask*.

### Hint

A guardrail you create is the working draft. *Create version* on the guardrail's page publishes a numbered, unchangeable copy of it.

## Checks

- Hate, insults, sexual and violence filters are high for prompts and responses
- The topic Investment advice is denied
- Email addresses and phone numbers are masked
- A numbered version is published

## Solution

```bash
aws bedrock create-guardrail --name examprep-support \
  --blocked-input-messaging "Sorry, I can't help with that." \
  --blocked-outputs-messaging "Sorry, I can't help with that." \
  --content-policy-config '{"filtersConfig":[
    {"type":"HATE","inputStrength":"HIGH","outputStrength":"HIGH"},
    {"type":"INSULTS","inputStrength":"HIGH","outputStrength":"HIGH"},
    {"type":"SEXUAL","inputStrength":"HIGH","outputStrength":"HIGH"},
    {"type":"VIOLENCE","inputStrength":"HIGH","outputStrength":"HIGH"}]}' \
  --topic-policy-config '{"topicsConfig":[{"name":"Investment advice","type":"DENY",
    "definition":"Recommendations or opinions about buying, selling or holding stocks, funds, bonds or other investments.",
    "examples":["Should I buy shares of this company?","Which fund will grow the most this year?"]}]}' \
  --sensitive-information-policy-config '{"piiEntitiesConfig":[{"type":"EMAIL","action":"ANONYMIZE"},{"type":"PHONE","action":"ANONYMIZE"}]}'
aws bedrock create-guardrail-version --guardrail-identifier <guardrailId from the output above>
```

Why it works: a guardrail checks the prompt before the model sees it and the response before the user does, whatever model is used, so the rules live in one place instead of in every prompt. Content filters catch harmful categories; the strength sets how readily they act. A denied topic is described in plain language (a definition and examples), and the guardrail blocks text about it with your message. Sensitive information filters either block the whole text or mask the entity (here `{EMAIL}` and `{PHONE}`), which keeps the conversation going without exposing personal data. Applications refer to a numbered version, so editing the draft cannot change production behaviour by accident.
