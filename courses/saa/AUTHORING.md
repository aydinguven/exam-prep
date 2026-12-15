# Writing content for SAA Trainer

The course teaches with lessons, speed cards, practice questions and a mock exam made of questions. Optional lab tasks run in the learner's own AWS account (see *Lab tasks in AWS* below).

| What | Where | Format |
|---|---|---|
| Lessons | `courses/saa/lessons/<competency-id>.md` | Markdown with frontmatter |
| Speed cards | `courses/saa/cards/<competency-id>.yaml` | YAML list |
| Practice questions | `courses/saa/questions/<competency-id>.yaml` | YAML list |
| Mock exam | `courses/saa/exams/exam-a.yaml` | YAML, the questions are inside the file |
| Guides | `courses/saa/guide/<id>.md` | Markdown with frontmatter |
| Lab tasks | `courses/saa/lab/tasks/<id>/task.md` and `task.mjs` | Markdown with frontmatter, and a JavaScript module |

Domains and competencies are in `course.json`. Every lesson, card and question names one competency.

## The reader

Has used AWS for some months, knows what EC2, S3 and a VPC are, and sits SAA-C03 within a month or two. The exam does not ask how to click or type something. It asks which design meets a list of requirements, and the answer turns on one or two words in the scenario ("least operational overhead", "most cost-effective", "within 15 minutes", "must not traverse the internet"). Teach the decision: what each service is for, the limit or property that rules it in or out, and what it is confused with.

## Sources

The exam guide and the AWS documentation on `docs.aws.amazon.com`. Check any number (limits, durations, retention periods, sizes) against the documentation before writing it down; leave a number out when you cannot confirm it. Use current service names and mention a recent old name once where the exam may still use it. Write every question yourself. Never copy or paraphrase questions from the real exam, from exam dumps or from commercial practice tests.

## Lessons

Frontmatter: `id` (the competency id, same as the file name), `title`, `domain`, `competency`, `order` (position inside the domain, from 1), `minutes` (reading time).

Sections, in this order:

1. `## The idea`: the problem this topic solves and the mental model, in plain words.
2. Two to five topic sections. Prefer comparison tables ("which one when") over prose lists.
3. `## Exam traps`: the wrong answers that look right, each with the reason it is wrong.
4. `## How the exam asks it`: a table of phrase in the scenario and what it points to.
5. `## Read more`: three to six links to `https://docs.aws.amazon.com/` pages, as markdown links.

900 to 2000 words. Stay near 1400 where the topic allows, and go above it only to teach something the exam guide covers. The course is meant to be the only resource the learner needs: every service on the exam guide's in-scope list is at least named, with what it is and when it is the answer, in the lesson of the competency it fits best. Services that only need to be recognised go into one small table, not into prose. A service that is retired or closed to new customers but still on the guide gets one clause that says so. No console click paths and no long CLI listings; a short policy or configuration snippet is fine where the syntax itself is tested (an IAM policy, a bucket policy, a lifecycle rule).

## Speed cards

```yaml
- id: sec-iam-c01
  competency: sec-iam
  front: An EC2 instance must read one S3 bucket. How does it get credentials?
  back: |
    An **IAM role** attached through an instance profile. Never access keys stored on the instance.
```

`id` is `<competency>-cNN`. The front is one question or requirement; the back is the answer in one to three lines (markdown). A card tests one fact or one decision that should take under 30 seconds: a limit, a default, "which service for this requirement", the difference between two things that get confused. 8 to 10 cards per competency.

## Questions

```yaml
- id: sec-iam-q01
  competency: sec-iam
  difficulty: 2
  stem: |
    A company runs a reporting application on Amazon EC2 instances. The application reads objects
    from one Amazon S3 bucket. A security review found long-lived access keys in the application's
    configuration file.

    Which solution removes the keys with the LEAST operational overhead?
  options:
    - text: Create an IAM role that allows read access to the bucket and attach it to the instances through an instance profile.
      correct: true
      why: The instances get temporary credentials that rotate on their own, and nothing is stored on disk.
    - text: Store the access keys in AWS Secrets Manager and rotate them every 30 days.
      why: This still uses long-lived user keys and adds rotation work that a role makes unnecessary.
    - text: Encrypt the configuration file with an AWS KMS key.
      why: The keys stay long-lived, and the instance now needs credentials to call KMS.
    - text: Make the bucket public and restrict it to the instances' IP addresses with a bucket policy.
      why: A public bucket is not acceptable, and instance addresses change.
  explain: |
    Applications on EC2 get AWS credentials from an IAM role. Any answer that keeps access keys is worse than the one that removes them.
  docs:
    - label: IAM roles for Amazon EC2
      url: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html
```

- `id`: `<competency>-qNN` for practice questions, `xa-NN` in mock exam A.
- `difficulty`: 1 a fact, 2 a normal scenario, 3 a scenario where two options are close. Most questions are 2.
- `stem`: markdown. A scenario with concrete requirements, then one question on its own line. Put the deciding word in capitals the way the exam does (MOST cost-effective, LEAST operational overhead). Do not write "(Select TWO.)": the app adds it from the number of correct options.
- `options`: exactly 4 with 1 correct (multiple choice), or 5 with 2 correct, or 6 with 3 correct (multiple response). About one question in seven is multiple response. Every option has `text` and `why`; the correct ones also have `correct: true`. `why` says why this option is right or wrong for this scenario, in one or two sentences.
- Wrong options must be things a half-prepared candidate would pick: real services and real features that fail one stated requirement. No joke options, no invented services, no "all of the above".
- Put the correct option in a different position from question to question. Options have about the same length; the correct one must not stand out by being the longest.
- `explain`: one to three sentences with the rule to remember.
- `docs`: optional, one or two links to `https://docs.aws.amazon.com/`.
- One question tests one decision. Do not ask the same decision twice in a file with other names.
- YAML: write `stem` and `explain` as block scalars (`|`). Put any `text` or `why` that contains `: `, ` #`, or starts with a quote, `[`, `{`, `*`, `&`, `!`, `%`, `@` or a backtick in double quotes.

At least 10 practice questions per competency. Add one for each further decision that the lesson teaches, numbered on from `q11`. Before writing one, check that neither the file nor the mock exam already asks that decision.

## Mock exam

`exams/exam-a.yaml`:

```yaml
id: exam-a
title: Mock exam A
minutes: 130
questions:
  - id: xa-01
    competency: res-ha
    ...
```

65 questions like the real exam, in mixed order, with the domains in the exam's proportions: 20 secure, 17 resilient, 15 high-performing, 13 cost-optimized. Every competency appears at least twice. No question repeats a decision that a practice question already asks with the same deciding detail.

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler. Spell a service's full name on first use in a lesson (Amazon Simple Queue Service (Amazon SQS)), then the short name.

## Lab tasks in AWS

A task builds something small in the learner's own AWS account and checks it through the AWS API. The learner pays for what it builds, so:

- **Cost first.** Prefer resources that cost nothing while they exist (IAM, security groups, VPCs without gateways, empty buckets and tables, queues, topics, Auto Scaling groups at 0 instances). Anything billed by the hour (NAT gateways, interface endpoints, load balancers, running instances, databases) needs a strong reason. The `cost:` line of the frontmatter says, in plain words, what the task costs and what would make it cost more. The app shows it before setup.
- **Names.** Every resource a task creates, or asks the learner to create, starts with `examprep-`; buckets are `lab.bucket(suffix)` (`examprep-<account>-<region>-<suffix>`). The complete cleanup in `scripts/aws-lab-cleanup.mjs` deletes by these names; a kind of resource it has no sweeper for yet needs one.
- **Setup starts over.** Running `setup` again puts the task back to its starting point, whatever the learner did. `reset` deletes everything, the learner's work included, and does not fail when nothing is there.
- **Never touch what is not ours.** A setting that exists once per account or Region (like Bedrock invocation logging) is only changed when it is unset or was made by a task; otherwise `setup` stops and says why.
- **Checks** are one function per line of `## Checks`, in order. They pass by returning and fail through `lab.fail(found, expected)`, `lab.expect(actual, expected, what)` or `lab.ok(cond, found, expected)`. Judge permissions with `lab.policyDecision` on the policies (`lab.rolePolicies(role)`), not by comparing JSON, so every correct policy passes.
- **Say what to do.** The numbered list under `## Task` describes the state to reach, so the sentence before it says what to change and introduces the list ("Change the bucket so that:", "Create three security groups in that VPC:"). Without it, a list of "Versioning is enabled" right after "Setup created it with weaker settings" reads as a description of what is already there.
- Task text may use `{{account}}` and `{{region}}`; the app fills them in. The solution gives both console steps and CLI commands, and says why it works.

Add the model solution to `tests/aws-solutions.mjs` and run `npm run test:aws -- <task>` against moto (see the README). A check moto cannot answer goes into `EMULATOR_GAPS` with the reason; a task moto cannot run at all goes into `SKIP`.

## Checks

```bash
npm run validate -- saa
```
