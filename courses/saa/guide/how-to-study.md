---
id: how-to-study
title: How to study
---

SAA-C03 is not a hands-on exam. You get 65 scenario questions in 130 minutes, and each one asks which design meets a list of requirements. This course is built around that.

## The loop for every topic

1. **Read the lesson.** It gives the idea, the comparisons that decide questions, the traps, and the phrases the exam uses.
2. **Answer the topic's practice questions.** After each answer the app shows why every option is right or wrong. Read the reasons for the wrong options too, even when you were right. Most exam questions are decided by knowing why three designs that look right fail.
3. **Review the speed cards** that are due. They hold the facts that have to be instant: limits, defaults, and "which service for this requirement".
4. **Come back to what you got wrong.** A new practice set starts with the questions you have not seen and the ones you missed. Readiness counts a question only when your latest answer to it was right.

The study plan lays these steps out day by day once you set an exam date in Settings.

## What readiness means

The readiness figure on the dashboard is mostly the share of practice questions you answered right at your last try. Lessons you read add a small part. Each domain counts by its weight in the exam: 30% secure, 26% resilient, 24% high-performing, 20% cost-optimized. It tells you where practice is still open. It is not a predicted exam score.

Sit the mock exam once, near the end, in one piece and without notes. A second sitting mostly measures how well you remember those 65 questions.

## Do not memorise answers

The questions here are written for this course from the AWS documentation. They are not exam questions, and collections that claim to be real exam questions break the exam's rules and are often wrong. What helps you in the exam is the reasoning: which requirement makes a service the wrong choice.

When you get a question wrong, write down the rule in one line ("SCPs limit, they never grant"; "a gateway endpoint exists only for S3 and DynamoDB"). Those lines are your revision sheet for the last two days.

## Use a real account if you can

The exam guide expects about a year of experience designing on AWS. If a service in a lesson is only a name to you, open its page in the AWS console of a free-tier account and click through creating one. Stop before the last step if it costs money. Seeing the options of a load balancer or a lifecycle rule once makes the questions about them much easier. Set a budget alert first, and delete what you create.

This course also has optional lab tasks: the app sets up a starting point in your own AWS account and checks what you build. Read **AWS lab setup** in the sidebar before you start one, because AWS bills your account for what the tasks build.

## The framework behind the questions

The exam guide says the exam checks whether you can design solutions based on the **AWS Well-Architected Framework**. The framework has six pillars: operational excellence, security, reliability, performance efficiency, cost optimization and sustainability. The four exam domains follow four of them: secure (security), resilient (reliability), high-performing (performance efficiency) and cost-optimized (cost optimization). When two options both work, the better one fits the pillar that the question names. "MOST cost-effective" is cost optimization, and "LEAST operational overhead" is operational excellence.

The **AWS Well-Architected Tool** in the console reviews a workload against the framework, at no charge. You answer questions for each pillar and get a list of risks and improvements. Lenses add questions for one kind of workload. If a scenario asks how to review an existing workload against AWS best practices, this tool is the answer. AWS Trusted Advisor is different: it runs automatic checks on the resources in an account.

## What the course covers and what it does not

The competencies follow the exam guide's four domains and 14 task statements, split into 20 topics. The guide also lists the services in scope, and the lessons name each of them with what it is for. The [exam guide](https://docs.aws.amazon.com/aws-certification/latest/solutions-architect-associate-03/solutions-architect-associate-03.html) is short and worth reading once at the start and once before the exam. Services change and get renamed. When a lesson and the current AWS documentation disagree, the documentation is right.
