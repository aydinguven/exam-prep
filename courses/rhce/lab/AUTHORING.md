# Writing content for RHCE Trainer

Everything the app shows is data in three places. Nothing has to be registered anywhere: files are picked up by name.

| Content | Location | Format |
|---|---|---|
| Lessons | `courses/rhce/lessons/<competency-id>.md` | Markdown with frontmatter |
| Tasks | `courses/rhce/lab/tasks/<task-id>/` | `task.md`, `setup.sh`, `check.sh`, `reset.sh` |
| Speed cards | `courses/rhce/cards/<domain-id>.yaml` | YAML list (the domain comes from each card's competency) |
| Mock exams | `courses/rhce/exams/exam-a.yaml` plus tasks `za-NN` | YAML |

Domain ids and competency ids are defined in `courses/rhce/course.json`. Use them exactly.

Working example to copy: `courses/rhce/lab/tasks/play-modules-01/`.

## The reader

Holds RHCSA-level Linux skills and has never used Ansible. Is sitting EX294 within a month. Explain each concept in plain words before using it and say why a playbook works. The exam has no internet: teach `ansible-doc <module>`, `ansible-doc -l` and `ansible-navigator doc`, because that is where the answer is on exam day.

## The lab

- Three VMs running RHEL 10, Rocky Linux 10 or AlmaLinux 10 (the user chooses; write for all three): `cp1`, `w1`, `w2`. Hostnames resolve from every machine. `cp1` is the **control node**; `w1` and `w2` are the **managed nodes**. The user logs in on `cp1` as `student`, has passwordless `sudo` on all three, and can already `ssh w1` / `ssh w2` from `cp1` with a key.
- On `cp1`, installed by `prepare-control-node.sh`: `ansible-core` (the AppStream package), `ansible-navigator` (from PyPI), `git`, `rhel-system-roles` (roles named `rhel-system-roles.<name>` under `/usr/share/ansible/roles`, and the collection `redhat.rhel_system_roles`), and the collections `ansible.posix` and `community.general` in `/usr/share/ansible/collections`.
- `ansible-navigator` runs playbooks inside a container image by default. The lab has no such image, so the user's `~/.ansible-navigator.yml` (written by the preparation script) turns the execution environment off and sets `mode: stdout`. Tasks about `ansible-navigator.yml` work on a file in the task's own project folder.
- Every machine has two empty 10 GB disks besides the system disk. Device names differ between hypervisors, so never write `/dev/sdb` in a task: storage tasks tell the user to use the Ansible fact or give the device in a variable file that `setup.sh` writes (`spare_disk 1` on `cp1`; on a managed node, the first disk in `lsblk -dn -o NAME,TYPE` that does not hold `/`).
- SELinux is enforcing and `firewalld` runs on all three, with `ssh` allowed.
- The machines have internet access (the system's BaseOS and AppStream repositories, Ansible Galaxy).
- The same VMs may be shared with the RHCSA Trainer app, whose tasks use the id prefixes `tool-`, `sw-`, `sh-`, `run-`, `disk-`, `fs-`, `sys-`, `nw-`, `usr-`, `sec-`, `qa-` and the paths `/opt/rhcsa` and `~/rhcsa-lab`. Never create or touch anything with those names.

## How a task is laid out

- Each task has its own project folder on `cp1`: `/home/student/rhce/<task-id>/`, owned by `student`. `setup.sh` creates it with an `ansible.cfg` and an `inventory` (unless writing those is the task), and any starting files. The task tells the user to work there and names the files to produce.
- The standard `ansible.cfg` a setup writes:

  ```ini
  [defaults]
  inventory = ./inventory
  remote_user = student
  host_key_checking = False

  [privilege_escalation]
  become = True
  ```

- Tasks name hosts and groups in the inventory (`web`, `db`, ...), not `w1`/`w2` directly, where that fits the wording.
- The user runs the playbook themselves; the checks then look at the managed nodes. A check also runs `ansible-playbook --syntax-check` on the named playbook as the lab user.

## What a task must never do

- Reboot a machine, or need one.
- Lock out the lab user: no changes to `student`, its `sudo` rule, `sshd` on port 22, the `ssh` firewall service, the first network connection, or the `cp1`/`w1`/`w2` lines in `/etc/hosts`.
- Leave SELinux permissive or disabled after `reset.sh`.
- Use names another task uses. Every user, group, package choice, file, service, volume group, mount point and firewall rule a task creates has a name unique across the course, and `reset.sh` removes it from every managed node.

The VS Code objectives (editing, pushing and running playbooks from the editor with a development container) cannot be checked from here and are covered in the `dev-git` lesson only.

## Lessons

Frontmatter: `id` (equals the competency id), `title`, `domain`, `competency`, `order` (position inside the domain, 1-based), `minutes` (reading time, 15-30).

Sections, in this order: `## The idea`, one or more how-to sections with commands and complete playbooks, `## Exam traps`, `## Find it on the system` (`ansible-doc`, `ansible-navigator doc`, example files), `## Try it` (safe commands to run on the lab). 600-1100 words. Every YAML block must be complete, valid YAML and right for ansible-core 2.16. Use fully qualified module names (`ansible.builtin.dnf`).

## Tasks

`task.md` frontmatter: `id` (equals the folder name), `title`, `domain`, `competency`, `host` (always `cp1`: the control node), `minutes` (5-25), `difficulty` (1-3), `kind` (`build` or `troubleshoot`), `snapshot` (`false` unless a wrong step could leave a machine unreachable), `docs` (optional list of `label` + `url` on `docs.ansible.com` or `docs.redhat.com`).

Body sections, exactly these headings:

- `## Task`: exam-style wording. State the project folder, the file names to create, and the exact end state on the managed nodes so it can be checked. Do not give away the modules.
- `## Hints`: 2-4 `### Hint` subsections, from gentle to nearly the answer.
- `## Checks`: a bullet list, one bullet per `check` line in `check.sh`, same order, same wording.
- `## Solution`: the complete playbook (and other files) in fenced blocks, the command to run it, then a short "Why it works" paragraph.

Scripts (bash, LF line endings, start with `#!/usr/bin/env bash` then `source "$LAB_DIR/lib.sh"`):

- They run on `cp1` as root through `sudo rhce setup|check|reset <id>`.
- Helpers from `lab/lib.sh` (shared by every course): `on_node <node> "<command>"` (runs as root on that machine), `wait_for <seconds> <command...>`, `check "<description>" <command...>` (passes if the command exits 0), `as_user "<command>"` (runs as the lab user from their home directory), `spare_disk [n]`, `wipe_disk <device>`, `fstab_drop <text>` (the last three act on `cp1` only).
- Files a setup writes into the project folder must end up owned by the lab user: `chown -R "$LAB_USER": "/home/$LAB_USER/rhce"`.
- `setup.sh` runs with `bash -e` and must be safe to run twice. It first calls the task's `reset.sh`, then creates the starting state.
- `check.sh` contains only `check` lines (plus variables). Each `check` line starts at column 0 with the word `check`, and its description matches the bullet in `task.md` word for word. Verify the end state the task asked for, not the modules used. Never leave anything behind.
- `reset.sh` removes the project folder and everything the playbook was meant to create, on every managed node. It must succeed when nothing is there.
- Troubleshooting setups hand the user a broken playbook, inventory or configuration with exactly one fault (two for difficulty 3) that has a single clear fix.

## Speed cards

One YAML list per domain file. Each card: `id` (`<competency>-cNN`), `competency`, `front` (what to produce from memory, one sentence), `back` (markdown, normally one fenced command or a minimal YAML task). A card tests one thing that should take under 30 seconds.

## Mock exam tasks

Same format as tasks, ids `za-01` upward. The exam is built like public practice exams: 16 to 18 short tasks in ONE project directory, `/home/student/rhce/exam-a/`, each naming the exact file to create and the group it targets. Task 1 has the user write `ansible.cfg` and the inventory (`dev` = `cp1` with a local connection, `test` = `w1`, `prod` = `w2`, `balancers` = `cp1`, `webservers` containing `prod`); every later task relies on them, and some reuse earlier work (the vault file feeds the users task, an installed role is applied later). `roles_path` and `collections_path` must keep the system directories after the project ones, or the system roles and installed collections disappear. Setups run several at once in no fixed order, so each one only creates the shared directory if missing, writes its own input files there and never deletes the directory; each reset removes only its own files and what its playbook did on the nodes. Checks run Ansible commands in the shared directory, then judge the end state on the nodes directly, so a broken task 1 does not zero the rest. `cp1` is a managed host for harmless work only (named files, a named user); never storage, package updates, SELinux mode, sshd or firewall changes. Unique names everywhere, no two tasks managing the same package, service, file or firewall rule on the same node, and only the storage task may touch a disk (the first empty disk of `w2`). Each domain's tasks add up to the domain's weight in `course.json` and the exam to 100.

## One text for three systems

The lab runs on RHEL 10, Rocky Linux 10 or AlmaLinux 10, and the login is `student` on all of them. Nothing in a lesson, task, card or script may depend on which one it is:

- Never name one system as "the" system. Say "RHEL 10" for what the exam uses and "the lab machines" for ours.
- Never rely on a repository file name or id (`almalinux-baseos.repo`, `rocky.repo`, `redhat.repo`), on the CRB repository (its id differs on RHEL), or on EPEL. Use only packages from BaseOS and AppStream.
- Never delete or rewrite files in `/etc/yum.repos.d` that the task did not create itself. On RHEL, `redhat.repo` is managed by the subscription.
- Defaults that differ (the `pool` line in `/etc/chrony.conf`, the text of `/etc/os-release`, the image's own extra user) must not be assumed: match by pattern, or have setup write the starting state.
- Scripts read the login from `$LAB_USER`; texts call it `student`.

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler.

## Facts that differ from older study material

Checked against the EX294 objectives on redhat.com on 2026-12-09.

- The objectives no longer include installing a control node. New: `ansible-navigator.yml`, running with both `ansible-navigator` and `ansible-playbook`, basic Git (clone, add), and VS Code with a development container.
- Red Hat names no collections in the objectives. This course uses `ansible.builtin`, `ansible.posix` (firewalld, mount, authorized_key... see `ansible-doc -l ansible.posix`), `community.general` (lvg, lvol, parted, filesystem is in `community.general`) and the system roles.
- Use `ansible.builtin.dnf` for packages, `ansible.builtin.systemd_service` or `ansible.builtin.service` for services, `ansible.builtin.user`/`group`, `ansible.builtin.cron`, `ansible.builtin.template`, `ansible.builtin.copy`, `ansible.builtin.lineinfile`, `ansible.builtin.unarchive`, `community.general.archive`, `ansible.posix.firewalld`, `ansible.posix.mount`, `ansible.posix.selinux`, `ansible.posix.seboolean`, `community.general.sefcontext`.

If you are not certain a module name, parameter or file is right for ansible-core 2.16 on RHEL 10, say so in the task's solution rather than guessing silently. Nothing in this course has been run on a real machine yet.
