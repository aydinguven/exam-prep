---
id: lab-setup
title: AWS lab setup
---

The exam has no hands-on part: every question is answered on screen, and you can pass with the lessons and questions alone. The lab tasks are an optional extra. Each one gives you a small design to build in **your own AWS account**, then checks what you built through the AWS API. Building a design once makes the questions about it much easier to answer.

## What it costs

The tasks use real AWS resources, and **AWS bills your account for them, not this app**. Most tasks build things that cost nothing while they exist (guardrails, prompts, roles, logging settings, a trail). Calling a foundation model costs a little for every request, and a few resources cost money for every hour they exist, for example an interface VPC endpoint. Each task page says what it builds and what that costs, before you set it up.

Three rules keep the bill near zero:

1. **Reset each task when you are done with it.** Reset deletes everything the task built. The app lists the tasks you set up and did not reset, with how long their resources have been in your account.
2. **Run the complete cleanup** at the end of each study session, or whenever you are not sure what is left. It deletes everything any lab task of any AWS course in this app made, in every Region you used, and then scans the account again to show you that nothing is left.
3. **Create the budget alert** in step 3 above. It e-mails you when your month's spending passes half of a limit you choose, when it passes the limit, and when AWS forecasts that it will. Budget alerts are free of charge.

What a cleanup cannot do: it cannot undo charges that a resource already ran up while it existed, and it does not touch anything the labs did not make.

## What you need

- **An AWS account you may use for practice.** Best is a separate account for learning only, for example a member account in your own AWS Organizations organization. **Never use an account of your employer or a production account.** The tasks create and delete IAM roles, Amazon Bedrock settings and other resources; they only touch resources whose names start with `examprep-`, but a mistake in a practice account costs nothing important.
- **Permissions to create what the tasks build**, including IAM roles. An administrator in a practice account has them. Do not use the root user: sign in as an IAM Identity Center user or an IAM user.
- **AWS CLI version 2** on this PC, version 2.32.0 or newer. You sign in from step 2 at the top of this page: press **Sign in to AWS**, and your browser opens the AWS sign-in page. The sign-in lasts up to 12 hours, and the same button renews it. A profile you already have in the AWS CLI works too. The app runs the `aws` command with the profile you choose. It never sees or stores your password or your keys.
- **The app running with its lab server**: `npm start` from the source, `npm run serve` after a build, or the Windows package (see the README). A copy of the app served as plain web pages cannot run lab tasks.

## How a task runs

1. **Set up in AWS** creates the starting point of the task: for example a guardrail with the wrong settings, or a bucket for logs. Running it again puts everything back to that starting point.
2. You solve the task yourself, in the AWS console or with the AWS CLI.
3. **Check in AWS** reads what you built and marks each check passed or failed, with what it found and what it expected.
4. **Reset in AWS** deletes everything the task made.

Before every action the app asks AWS who the profile is, and **refuses to run if the account is not the one you confirmed** in step 2 above. Everything the tasks make has a name that starts with `examprep-` and, where AWS allows tags, the tag `exam-prep-lab`. Task text shows your account ID and Region in place of the `{{account}}` and `{{region}}` placeholders.

## Set it up

Work through the three steps at the top of this page: accept the costs, sign in to AWS and confirm the account, and create the budget alert. Then open **Tasks**.
