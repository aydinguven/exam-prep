# Exam prep

A study app for certification exams that runs on your own PC. For hands-on exams it is paired with three real practice machines it creates for you: you read a lesson, solve an exam-style task on a real system against the clock, and a script checks your work. For a multiple-choice exam it gives you lessons, scenario questions with the reason for every answer, and a timed mock exam.

![The dashboard of a course in progress: readiness, progress per exam domain, today's plan and what to do next](docs/screenshots/dashboard.png)

## Courses

| Course | Exam | Lessons | Practice tasks | Mock exams | Speed cards | Run on a real lab |
|---|---|---|---|---|---|---|
| CKA Trainer | Certified Kubernetes Administrator | 32 | 81 | 2 | 200 | yes |
| CKAD Trainer | Certified Kubernetes Application Developer | 28 | 83 | 2 | 223 | yes |
| RHCSA Trainer | Red Hat Certified System Administrator (EX200, RHEL 10) | 20 | 42 | 1 | 157 | not yet |
| RHCE Trainer | Red Hat Certified Engineer in Ansible (EX294) | 13 | 32 | 1 | 103 | not yet |
| SAA Trainer | AWS Certified Solutions Architect - Associate (SAA-C03) | 20 | 215 questions, 10 optional AWS tasks | 1 | 190 | the tasks: in your own AWS account |
| AIF Trainer | AWS Certified AI Practitioner (AIF-C01) | 16 | 160 questions, 4 optional AWS tasks | 1 | 144 | the tasks: in your own AWS account |
| Spring Trainer | Spring Certified Professional (2V0-72.22) | 17 | 170 questions | 1 | 153 | no lab: the exam is all questions |

The two Kubernetes courses share one three-node cluster on Ubuntu 24.04. The two Red Hat courses share three machines running AlmaLinux 10, Rocky Linux 10 or Red Hat Enterprise Linux 10. **The Red Hat courses were written from documentation and have not been run on real machines yet**: expect to fix things the first time.

SAA Trainer needs no machines. SAA-C03 is 65 multiple-choice and multiple-response questions, so the course practises with questions instead of tasks, and its mock exam is 65 questions in 130 minutes, answered and scored in the app. Its lessons and questions were written from the AWS exam guide and documentation and have not been reviewed by a second person: when one disagrees with the AWS documentation, the documentation is right.

Both AWS courses also have **optional lab tasks that run in your own AWS account**: setup creates a starting point, you build the solution in the console or with the CLI, and the check reads what you built through the AWS API. **The resources cost money while they exist, and AWS bills your account for them.** Each task says what it builds and what that costs; most cost nothing or a few cents. The app runs your own AWS CLI v2 with the profile you choose and never sees your keys. Before every action it checks that the profile reaches the account you confirmed. Everything the tasks make is named `examprep-...`. **AWS lab setup** (under Guides) walks through the cost warning, the profile and account, and a budget alert by e-mail. It also lists the tasks you set up and did not reset, and has a **complete cleanup** that deletes everything any task made, in every Region you used, and then scans the account again. The tasks were tested against an AWS emulator (moto), not against a real account; the guardrail task was tested against neither. Readiness counts only the questions, so you can pass without them.

AIF Trainer works the same way. AIF-C01 is a foundational exam of 65 questions in 90 minutes on AI, machine learning and generative AI concepts and the AWS services for them, so it has no lab either. It follows version 1.2 of the exam guide, which covers agents, the Model Context Protocol and Amazon Bedrock AgentCore. Like SAA's, its content has not been reviewed by a second person, and services in this area change quickly: when the course and the AWS documentation disagree, the documentation is right.

Spring Trainer has no lab at all. The Spring Professional Develop exam (2V0-72.22) is 60 questions in 130 minutes on Spring Core, data access, Spring MVC, testing, security and Spring Boot, and it asks what Spring does, not for code to be written. The course follows Broadcom's exam guide of January 2024, which names Spring Framework 5.3 and Spring Boot 2.5 as its references: the lessons and questions teach those versions and mark where Spring Framework 6 and Spring Boot 3 differ. The guide gives no weight per section and only a scaled passing score, so the section weights and the 75% pass mark are this app's own. The content was written from the Spring documentation and has not been reviewed by a second person: when the course and the documentation disagree, the documentation is right.

## What it does

- **Lessons** for every competency on the exam's published list, each ending in commands to try on your lab.
- **Practice tasks** worded like the exam. A script prepares the lab (sometimes by breaking it on purpose), you solve the task against a time budget, and a second script checks each requirement.
- **Mock exams** with the real exam's length and domain weights, and no hints until you finish.
- **Practice questions** (in courses for multiple-choice exams): a scenario, four to six options, and after you answer, why each option is right or wrong. Questions you miss come back first.
- **Speed cards** with spaced repetition for the commands you must know by heart.
- **A study plan** laid out day by day from your exam date, and a readiness score weighted like the exam.
- **A lab it builds for you** on Proxmox, Hyper-V or VMware, or on machines you bring. It starts and stops the VMs and takes snapshots, so a broken machine is one click from fixed.
- **Everything stays on your PC.** No account and no server; progress lives in your browser and can be exported to a file.

## A look at the app

| | |
|---|---|
| ![Course picker with the four courses](docs/screenshots/courses.png) | ![A practice task: setup command, timer, task text, hints and the check step](docs/screenshots/task.png) |
| **Pick a course.** Each keeps its own progress, plan and lab settings. | **A task.** Set up, solve it on the lab against the clock, then check. |
| ![A lesson on Kubernetes RBAC](docs/screenshots/lesson.png) | ![The study plan, one topic per day up to the exam date](docs/screenshots/study-plan.png) |
| **A lesson.** The idea first, then the fastest commands and the exam traps. | **The study plan.** One block per day, counted back from your exam date. |

![Lab setup: choose where the VMs live and which system they run, enter your network, then run four steps](docs/screenshots/lab-setup.png)

**Lab setup.** Choose where the three VMs live, fill in your network, and run the steps. The first step only checks and changes nothing.

## The terminal is built in

You do not need a separate ssh window. The app opens shells on the lab machines right beside what you are reading, over the same ssh key the lab setup uses.

![The Build the cluster guide on the left, and a terminal docked on the right with tabs for cp1, w1 and w2](docs/screenshots/terminal-guide.png)

- **One tab per machine.** Open `cp1`, `w1` and `w2` next to each other, up to three shells at once.
- **Put it where you like.** Dock it on the right or at the bottom, or float it as a window you can drag and resize.
- **It stays open.** Move between lessons, tasks and guides and the shells keep running; hide the terminal and they are still there when you bring it back.
- **Copy and paste** with Ctrl+Shift+C and Ctrl+Shift+V, as in a Linux terminal.

![A task page with the terminal docked at the bottom](docs/screenshots/terminal-task.png)

**Docked under a task.** The task text stays in view while you work, and **Run setup on cp1** runs the task's setup for you.

## Work in the app, not around it

| | |
|---|---|
| ![A task with the first hint shown and the list of checks open](docs/screenshots/task-hints.png) | ![A speed card with its answer shown and four grading buttons](docs/screenshots/cards.png) |
| **Hints and checks.** Reveal hints one at a time; each is recorded with your attempt. **Run check on cp1** runs the check on the lab and records what passed, or tick the checks by hand. | **Speed cards.** Say the command, reveal it, grade yourself with keys 1 to 4. Cards you miss come back sooner. |

![The start screen of a mock exam: snapshot, prepare all tasks, then start the clock](docs/screenshots/exams.png)

**Mock exams.** One button prepares every task on the lab, another checks the cluster's health first, and the clock keeps running if you close the page.

| | |
|---|---|
| ![A practice question after answering: the chosen option marked wrong, the right one marked, a reason under every option and the rule to remember](docs/screenshots/question.png) | ![A mock exam made of questions: numbered questions with answered and flagged ones marked, a countdown, and one question with its options](docs/screenshots/question-exam.png) |
| **A practice question** (SAA Trainer). After you answer, every option gets its reason, and the rule to remember links to the lesson. | **A mock exam of questions.** 65 questions against the clock; flag the ones to revisit, hand in, and see the result per domain. |

The terminal pictures were taken on a real lab before its cluster was built. The progress shown in the pictures is sample data.

## Quick start

You need [Node.js](https://nodejs.org) 22 or newer. For the practice tasks you also need a place to run three small VMs (12 GB of memory in total): a Proxmox host, Hyper-V, VMware, or machines of your own.

```powershell
git clone https://github.com/aydinguven/exam-prep.git
```

```powershell
cd exam-prep
```

```powershell
npm install
```

```powershell
npm run check-setup
```

```powershell
npm start
```

Open http://localhost:5173, pick a course, and follow **Lab setup** in the sidebar to create the practice machines.

### Built version and Windows package

`npm run build` followed by `npm run serve` runs the built app on the same address, with the same lab server as `npm start` (lab machines, terminal and AWS lab tasks), without Vite. The Windows package is that build with its own `node.exe`; `npm run package:win` makes it in `release/` (a folder and a ZIP). It can be made on Windows, macOS or Linux: on Windows it ships the `node.exe` that runs the script, elsewhere it downloads the same Node.js version for Windows (x64) from nodejs.org and checks its SHA-256 (`EXAM_PREP_NODE_EXE` names a `node.exe` to use instead). Unzip it, double-click **launch.bat**, and nothing else needs installing for the questions, lessons and mock exams. Labs still need what they always need on this PC: the OpenSSH client and an ssh key for lab machines (and Windows started elevated for Hyper-V, with **launch-admin.bat**), or the AWS CLI v2 for AWS lab tasks. The server only answers requests addressed to `127.0.0.1` or `localhost`.

**New here? [INSTALL.md](INSTALL.md) is the step-by-step guide**, from installing Node.js to your first task, with a troubleshooting table.

`npm run check-setup` tells you what this PC is missing (Node.js version, ssh, an ssh key, the tools some lab platforms need) and changes nothing.

## How it works

```mermaid
flowchart TB
  app["<b>Your PC</b><br/>the app in your browser<br/>lessons, tasks, timer, progress"]
  host["<b>Proxmox, Hyper-V or VMware</b><br/>runs the three VMs"]
  cp1["<b>cp1</b><br/>you work here"]
  w1["<b>w1</b>"]
  w2["<b>w2</b>"]
  app -- "create, start, stop, snapshot" --> host
  app -- "ssh: set up, check and reset a task" --> cp1
  host -. "hosts" .-> cp1
  cp1 -- "ssh" --> w1
  cp1 -- "ssh" --> w2
```

Grading happens on the lab, not in the browser. Each task has a `setup.sh`, a `check.sh` and a `reset.sh` that run on the lab itself, so a pass means the system really is in the state the task asked for.

## What has been tested

| | Status |
|---|---|
| CKA and CKAD courses | Run on a real cluster. |
| RHCSA and RHCE courses | Written from documentation; never run on real machines. Tasks whose author was unsure of a command say so in their solution. |
| SAA and AIF courses | Written from the AWS exam guides and documentation. The questions are original and have had no second review; no one has compared them with a real exam. |
| Spring course | Written from Broadcom's exam guide and the Spring reference documentation of the versions the guide names. The questions are original and have had no second review; no one has compared them with a real exam. |
| SAA and AIF lab tasks | Run end to end (setup, check, solution, check, reset, complete cleanup) against the moto AWS emulator by `npm run test:aws`. Never run against a real AWS account. The guardrail task cannot run on moto. |
| Proxmox VE | Run against a real host, with the Kubernetes courses. |
| Hyper-V, vCenter, ESXi, own machines | Written from the vendors' documentation and checked by tests of the commands they generate. Never run against the real thing. |

Found something that does not work? The **Check** step in Lab setup and `sudo <course> doctor` on `cp1` are the places to start.

---

The rest of this page is reference for people who change the project or add a course.

## Using the app

The course is part of the address (`#/cka/...`, `#/ckad/...`), and the sidebar has a switch. Each course keeps its own progress, study plan and lab settings in the browser; export them from Settings.

## How it fits together

- **The app** (`src/`) teaches (lessons, speed cards), hands out exam-style tasks, times you, and tracks readiness per exam domain. It reads the active course's content and never names a course itself.
- **The lab** is three VMs (`cp1`, `w1`, `w2`). The **Lab setup** page creates them on the platform you pick (see [Lab platforms](#lab-platforms)) while `npm run dev` is running, starts and stops them, and takes snapshots.
- **The course command** on `cp1` prepares, checks and resets each task. It is the same script for every course, installed under the course's own name:

```bash
sudo cka setup ts-nodes-01    # prepare (may break something on purpose)
sudo cka check ts-nodes-01    # verify; prints a line to paste into the app (-v for failure details)
sudo cka reset ts-nodes-01    # clean up
sudo cka doctor               # check nodes, add-ons and tools
```

Set the `cp1` SSH target (`ubuntu@IP_OF_CP1`) in **Settings** to run these from the app, and to sync the lab folder to `cp1`. From the command line:

```powershell
npm run sync-lab -- cka ubuntu@IP_OF_CP1
```

## Layout

| Path | Contents |
|---|---|
| `src/` | The app. Shared by every course |
| `scripts/` | Dev-server bridge to the lab (ssh), content checks. `scripts/courses.mjs` is the one place that loads courses |
| `scripts/platforms/` | One file per lab platform, plus what they share. `index.mjs` is the only file the rest of the app talks to |
| `lab/` | Lab scripts every course shares, with `@@NAME@@` placeholders for a course's names: the command (`trainer`), `lib.sh`, `install.sh`, `proxmox/` |
| `tests/` | Run once per course |
| `courses/<id>/course.json` | What makes a course: name, command, exam facts, domains and competencies, study plan, guide pages, lab defaults |
| `courses/<id>/lessons/` | One lesson per competency (markdown) |
| `courses/<id>/cards/` | Speed cards (YAML) |
| `courses/<id>/exams/` | Mock exam definitions: a list of tasks, or the questions themselves |
| `courses/<id>/questions/` | Practice questions (YAML), in courses that have them |
| `courses/<id>/guide/` | Lab setup, cluster, exam day |
| `courses/<id>/lab/tasks/<task>/` | Each task: `task.md` (shown in the app), `setup.sh`, `check.sh`, `reset.sh` |
| `courses/<id>/lab/` | The course's own lab files: `addons/`, `doctor.sh` (its health checks), optional `install-course.sh`, `AUTHORING.md` |
| `build/lab/<id>/` | Generated: the lab folder that goes to `cp1` (`npm run assemble-lab`) |

The lab folder on `cp1` is assembled from `lab/` (placeholders filled in from `course.json`) plus `courses/<id>/lab/`. Syncing from the app or with `npm run sync-lab` does this for you.

## Lab platforms

Lab setup starts with "Where the lab VMs live". The choice is saved per course with the other lab settings; settings saved before this choice existed are Proxmox settings and keep working unchanged.

| Platform | How the app reaches it | Needs on this PC | Create VMs | Power, snapshots, remove |
|---|---|---|---|---|
| Proxmox VE | ssh to the host as root | ssh | yes | yes |
| VMware vCenter | the `govc` tool | `govc` on PATH | yes | yes |
| VMware ESXi (ssh) | ssh to the host as root (works without vCenter) | ssh | yes | yes |
| Hyper-V on this PC | Windows PowerShell | Hyper-V enabled, `qemu-img.exe` on PATH, `npm run dev` started elevated | yes | yes |
| My own machines | ssh to three machines you made | ssh | no: it only names them and shares a key | no |

**Only Proxmox has been run against a real host.** The vCenter, ESXi, Hyper-V and own-machines code was written from the vendors' documentation and checked by tests of the commands it generates. Expect to fix details the first time you use one; the Check step is read-only and is the place to start.

- **Created VMs** are cloud images of the course's system (Ubuntu 24.04 with the user `ubuntu` for the Kubernetes courses; see [what a course can ask of the lab](#what-a-course-can-ask-of-the-lab) for the Red Hat ones) with 2 vCPU, 4 GB memory and a 30 GB disk, and this PC's ssh key. Outside Proxmox they are called `<command>-cp1` and so on (`cka-cp1`), carry the course's tag in their notes, and no VM without that tag (on ESXi: outside the lab's own datastore folder) is ever started, stopped, restored or removed.
- **Your own machines** need the course's system (Ubuntu 24.04, or a RHEL 10 family system for the Red Hat courses), a fixed address, a user that can use sudo without a password, and this PC's ssh key. The app renames them to `cp1`, `w1`, `w2` unless they already run Kubernetes.
- **Logging in.** Proxmox and ESXi take this PC's ssh key by default, or the root password; vCenter always needs a password. A password is typed into Lab setup and handed to the dev server, which keeps it in memory until it stops. It is never stored in the browser, in the progress export or on disk, and reaches `ssh` and `govc` through their environment, not their command line.
- **A create run** on Proxmox lives on the host. On the other platforms it runs inside `npm run dev`: you can leave the page, but stopping the dev server stops the run (running it again finishes what is missing).

To add a platform, add a file in `scripts/platforms/` that exports `meta`, `validate`, `getState` and `runStep`, and list it in `index.mjs`. The wizard builds its form from `meta`.

### What a course can ask of the lab

A course's `course.json` decides what its three VMs are. Everything is optional; without it a course gets Ubuntu 24.04 and a Kubernetes cluster.

| Key | Meaning |
|---|---|
| `lab.os` | The system of the VMs: `id` and `version` as in `/etc/os-release` (`ID` or `ID_LIKE`, `VERSION_ID`), `name`, `slug` (part of the template's name), `user` (the image's login, or with `ownUser: true` a login the lab creates itself, the same on every system), `hostsFamily` (which cloud-init `/etc/hosts` template the system uses: `debian` or `redhat`), and `images` with a download address per format: `qcow2` (Proxmox, Hyper-V), `ova` (vCenter), `vmdk` and `vmdkSums` (ESXi) |
| `lab.os.variants` | Instead of one `name`, `slug` and `images`: a list of systems the user chooses between under **System** in Lab setup, each with `key`, `name`, `slug` and `images`. The first is the default. `ownImage: true` marks a system without a public download: Lab setup then asks for the path of the image file. `family` names them all for messages. |
| `lab.extraDisks` | Sizes in GB of empty disks every VM gets besides its system disk |
| `kubernetes` | `false` for plain machines: the shared scripts then leave out everything about a cluster |
| `exam.basis` | What the exam is based on, shown under the course name ("RHEL 10") |

A platform that has no image in the format it needs, or cannot add extra disks, says so in Lab setup and in its Check step instead of trying. For the Red Hat courses that is vCenter and ESXi (no VMware image is published): create the machines yourself there and use "My own machines". Extra disks are added on Proxmox and Hyper-V.

In the shared lab scripts (`lab/`), lines between `#@@BEGIN KUBERNETES` and `#@@END KUBERNETES` (also `NOT_KUBERNETES`, `EXTRA_DISKS`) are kept or dropped per course.

## Courses share one lab

Every course uses its own names, so several can be installed on the same three nodes:

| | CKA Trainer | CKAD Trainer |
|---|---|---|
| Command on `cp1` | `cka` | `ckad` |
| Lab folder on `cp1` | `~/lab` | `~/ckad-lab` |
| Files on `cp1` | `/opt/cka`, `/etc/cka-lab.conf` | `/opt/ckad`, `/etc/ckad-lab.conf` |
| Task ids and namespaces | `f-`, `ts-`, `arch-`, `net-`, `work-`, `stor-`, `xa-`, `xb-` | `base-`, `des-`, `dep-`, `obs-`, `env-`, `svc-`, `ma-`, `mb-` |
| Proxmox folder and default VM ids | `/root/cka-lab`, 9000, 201-203 | `/root/ckad-lab`, 9010, 211-213 |
| Browser storage | `cka-*` | `ckad-*` |

`npm run validate` and `npm test` fail when two courses would clash on any of these.

RHCSA Trainer and RHCE Trainer share their machines the same way: commands `rhcsa` and `rhce`, folders `~/rhcsa-lab` and `~/rhce-lab`, default VM ids 9020 with 221-223 and 9030 with 231-233.

## Add a course

1. Create `courses/<id>/` (`<id>`: lower-case letters and digits) with a `course.json`. Copy an existing one and change every value under `cli` and `lab` so nothing is shared with another course.
2. Add `lessons/`, `cards/`, `exams/`, `guide/` and `lab/tasks/`, plus a script that installs what the course's tasks need on the machines (`lab/addons/install-addons.sh` in the Kubernetes courses, `lab/prepare-nodes.sh` in RHCSA) and `lab/doctor.sh` to check it. For a course that is not about Kubernetes, start from `courses/rhcsa`. `courses/<id>/lab/AUTHORING.md` of an existing course describes the formats.
3. Run the checks below. Nothing under `src/`, `scripts/`, `lab/` or `tests/` needs to change; the course appears in the app on the next start.

### A course without a lab

An exam that is all questions needs no machines. Such a course has `"lab": false` in its `course.json` and no `cli`, no `clusterGuide` and no `lab/` folder; start from `courses/spring`, which is such a course, or from `courses/saa`; the `AUTHORING.md` of each describes the formats.

- `questions/*.yaml` holds the practice questions: `id`, `competency`, `difficulty`, `stem`, `options` (each with `text`, `why`, and `correct: true` on the right ones), `explain` and optional `docs`. Four options with one correct, five with two, or six with three.
- An exam file lists its questions in full under `questions:` instead of naming tasks, so they stay out of practice. `validate` checks that the domains get the share of questions their weight asks for.
- `exam.itemsLabel` in `course.json` says what the exam is made of ("multiple-choice and multiple-response questions").

The app then leaves out Tasks, Lab setup, the terminal and the lab power control, shows Questions in the sidebar, and counts readiness from the questions answered right at the last try. A course with a lab may have `questions/` as well: they count next to its tasks.

### A course with AWS lab tasks

A question course can add optional tasks that run in the user's own AWS account: `"lab": { "kind": "aws" }` and `"cli": { "code": "SAA" }` in `course.json`, a `lab-setup` guide, and tasks under `lab/tasks/<id>/` with a `task.md` (with `host: aws` and a `cost:` line) and a `task.mjs` instead of shell scripts. `task.mjs` exports `setup(lab)`, `reset(lab)` and `checks`, one function per line of `## Checks`. The `lab` object runs the AWS CLI (`lab.call`, `lab.find`, `lab.gone`), fails checks with what it found and expected (`lab.fail`, `lab.expect`, `lab.ok`), and has helpers for buckets, roles, VPCs, IAM policy evaluation and Lambda code (`scripts/aws-lab.mjs`, `scripts/aws-lab-helpers.mjs`). Every name a task makes starts with `examprep-`, which is how the complete cleanup (`scripts/aws-lab-cleanup.mjs`) finds it; a task that makes a kind of resource the cleanup does not know yet needs a sweeper there. Task text may use `{{account}}` and `{{region}}`. AWS lab tasks do not count toward readiness.

## Checks

```powershell
npm run validate
```

```powershell
npm run build
```

```powershell
npm test
```

`validate`, `review` and `test:checks` take a course id to look at one course only, for example `npm run validate -- ckad`. `build` and `test` always cover every course.

`validate` checks every lesson, task, card, question and exam for structural mistakes (matching ids, check counts, valid YAML, allowed doc links, exam points per domain, the shape of every question), every `course.json`, and that courses do not clash. `npm run review` goes further: check wording against `task.md` word for word, namespaces and paths staying inside their own task, cleanup in `reset.sh`, names of another course, and a table of lessons, tasks and cards per competency. It only reports.

`npm test` runs every test for every course, and one test that fails if anything under `src/`, `scripts/`, `lab/` or `tests/` names a course. On Windows, run it from Git Bash: in PowerShell the bash-based tests skip themselves.

`npm run test:aws` runs every AWS lab task (setup, a failing check, the model solution from `tests/aws-solutions.mjs`, a passing check, a second setup, reset) and then the complete cleanup against an AWS emulator, never a real account: it refuses to start without `AWS_ENDPOINT_URL`. Start moto first (`pip install "moto[server]"`, then `MOTO_IAM_LOAD_MANAGED_POLICIES=true moto_server -p 5055`) and set `AWS_ENDPOINT_URL=http://127.0.0.1:5055`, `AWS_ACCESS_KEY_ID=test` and `AWS_SECRET_ACCESS_KEY=test`. It needs the AWS CLI v2 and takes about 15 minutes; `npm run test:aws -- sec-iam-01` runs one task.

`npm run test:checks` runs every `check.sh` with and without details against stand-in commands, to prove that asking for details never changes a result. It needs Git Bash (found on its own on Windows; set `LAB_BASH` if it lives elsewhere) and takes several minutes; `npm run test:checks -- cka ok` runs one course in one mode. `LAB_SHARDS` sets how many tasks run side by side.

## Coming from the separate CKA and CKAD apps

- Progress is stored per browser address. The CKA app also ran on port 5173, so its progress shows up here by itself. The CKAD app ran on port 5174: open the old app, **Settings -> Export**, then import the file in this app under the CKAD course.
- Nothing changes on the lab. Commands, folders and result lines on `cp1` and on the Proxmox host keep their names. Sync the lab once from Settings: the scripts moved, so the app reports the copy on `cp1` as out of date until you do.
