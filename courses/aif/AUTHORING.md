# Writing content for AIF Trainer

The course teaches with lessons, speed cards, practice questions and a mock exam made of questions. Optional lab tasks run in the learner's own AWS account. The format of all of it, lab tasks included, is the one SAA Trainer uses (`courses/saa/AUTHORING.md`).

| What | Where | Format |
|---|---|---|
| Lessons | `courses/aif/lessons/<competency-id>.md` | Markdown with frontmatter |
| Speed cards | `courses/aif/cards/<competency-id>.yaml` | YAML list |
| Practice questions | `courses/aif/questions/<competency-id>.yaml` | YAML list |
| Mock exam | `courses/aif/exams/exam-a.yaml` | YAML, the questions are inside the file |
| Guides | `courses/aif/guide/<id>.md` | Markdown with frontmatter |

Domains and competencies are in `course.json`. Every lesson, card and question names one competency.

## The reader

Uses AI on AWS but does not build it: a business analyst, product manager, project lead, or developer new to machine learning, with up to six months of exposure to AI/ML on AWS. Knows the core AWS services by name (EC2, S3, Lambda, IAM) and sits AIF-C01 within a month or two. The exam asks no code and no math. It asks what a term means, which AWS service or approach fits a business need, and what a technique costs or risks. Answers turn on one or two words ("without labeled data", "LEAST operational overhead", "no ML expertise", "must cite its sources", "reduce hallucinations"). Teach the idea in plain words first, then the decision: which service or technique for which need, and what it is confused with.

## Sources

The exam guide (its text is in `/tmp/claude-0/s/719151458252/scratchpad/aif/exam-guide.txt`) and the AWS documentation on `docs.aws.amazon.com`. Several services in the guide are new and may be newer than what you remember: Amazon Bedrock AgentCore (and its Identity and Policy features), Strands Agents, Kiro, Amazon Quick, Amazon Nova, AWS Transform, Amazon Bedrock Prompt Management, Amazon Bedrock Model Evaluation. Read their current documentation before you write about them, and describe them only as far as the documentation does. Strands Agents is documented on `strandsagents.com`, Kiro on `kiro.dev`, the Model Context Protocol on `modelcontextprotocol.io`; links there are allowed. Check any number (limits, durations, retention periods, sizes) against the documentation before writing it down; leave a number out when you cannot confirm it. Use current service names and mention a recent old name once where the exam may still use it. Write every question yourself. Never copy or paraphrase questions from the real exam, from exam dumps or from commercial practice tests.

## Lessons

Frontmatter: `id` (the competency id, same as the file name), `title`, `domain`, `competency`, `order` (position inside the domain, from 1), `minutes` (reading time).

Sections, in this order:

1. `## The idea`: the problem this topic solves and the mental model, in plain words.
2. Two to five topic sections. Prefer comparison tables ("which one when") over prose lists.
3. `## Exam traps`: the wrong answers that look right, each with the reason it is wrong.
4. `## How the exam asks it`: a table of phrase in the scenario and what it points to.
5. `## Read more`: three to six links to `https://docs.aws.amazon.com/` pages (or the other allowed sites in `course.json`), as markdown links.

900 to 1300 words. No code beyond a short example where it explains an idea (a prompt template, a few-shot prompt, a policy). No formulas beyond the plain-words meaning of a metric (precision: of the items the model flagged, how many were right).

## Speed cards

```yaml
- id: ml-services-c01
  competency: ml-services
  front: Which service turns speech in a recording into text?
  back: |
    **Amazon Transcribe.** Its opposite, text to speech, is Amazon Polly.
```

`id` is `<competency>-cNN`. The front is one question or requirement; the back is the answer in one to three lines (markdown). A card tests one fact or one decision that should take under 30 seconds: a limit, a default, "which service for this requirement", the difference between two things that get confused. 8 to 10 cards per competency.

## Questions

```yaml
- id: fm-design-q01
  competency: fm-design
  difficulty: 2
  stem: |
    A company wants an assistant that answers employee questions from its internal HR policies.
    The policies change every month, answers must be based on the current documents, and the
    company has no machine learning team.

    Which approach meets these requirements with the LEAST operational overhead?
  options:
    - text: Connect the policy documents to an Amazon Bedrock knowledge base and generate answers with retrieval augmented generation (RAG).
      correct: true
      why: The assistant retrieves the current documents at question time, and updating the data source needs no retraining.
    - text: Fine-tune a foundation model on the policy documents every month.
      why: Each change needs a new training job, and a fine-tuned model can still answer from outdated knowledge.
    - text: Pre-train a new foundation model on the policy documents.
      why: Pre-training needs huge data, cost and expertise, far beyond what the requirement asks.
    - text: Paste the full set of policies into a prompt template that every question uses.
      why: The documents are reread and billed as input tokens on every question, and a large set may not fit the context window.
  explain: |
    When answers must come from current, changing company documents, use RAG. Fine-tuning changes how a model behaves, not what current facts it can look up.
  docs:
    - label: Amazon Bedrock Knowledge Bases
      url: https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base.html
```

- `id`: `<competency>-qNN` for practice questions, `xa-NN` in mock exam A.
- `difficulty`: 1 a fact, 2 a normal scenario, 3 a scenario where two options are close. Most questions are 2.
- `stem`: markdown. A short scenario (one to four sentences) with concrete requirements, then one question on its own line. Some questions may ask for a definition ("Which term describes ..."), but most should put the concept in a business situation, as the exam does. Put the deciding word in capitals the way the exam does (MOST cost-effective, LEAST operational overhead). Do not write "(Select TWO.)": the app adds it from the number of correct options.
- `options`: exactly 4 with 1 correct (multiple choice), or 5 with 2 correct, or 6 with 3 correct (multiple response). About one question in seven is multiple response. Every option has `text` and `why`; the correct ones also have `correct: true`. `why` says why this option is right or wrong for this scenario, in one or two sentences.
- Wrong options must be things a half-prepared candidate would pick: real services and real features that fail one stated requirement. No joke options, no invented services, no "all of the above".
- Put the correct option in a different position from question to question. Options have about the same length; the correct one must not stand out by being the longest.
- `explain`: one to three sentences with the rule to remember.
- `docs`: optional, one or two links to `https://docs.aws.amazon.com/`.
- One question tests one decision. Do not ask the same decision twice in a file with other names.
- YAML: write `stem` and `explain` as block scalars (`|`). Put any `text` or `why` that contains `: `, ` #`, or starts with a quote, `[`, `{`, `*`, `&`, `!`, `%`, `@` or a backtick in double quotes.

10 practice questions per competency.

## Mock exam

`exams/exam-a.yaml`:

```yaml
id: exam-a
title: Mock exam A
minutes: 90
questions:
  - id: xa-01
    competency: fm-design
    ...
```

65 questions like the real exam, in mixed order, with the domains in the exam's proportions: 13 `ml`, 16 `gen`, 18 `fm`, 9 `rai`, 9 `gov`. Every competency appears at least twice. No question repeats a decision that a practice question already asks with the same deciding detail.

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler. Spell a service's full name on first use in a lesson (Amazon SageMaker AI), then the short name. Spell out an abbreviation on first use (retrieval augmented generation (RAG)).

## Checks

```bash
npm run validate -- aif
```
