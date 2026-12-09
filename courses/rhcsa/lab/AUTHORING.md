# Writing content for RHCSA Trainer

Everything the app shows is data in three places. Nothing has to be registered anywhere: files are picked up by name.

| Content | Location | Format |
|---|---|---|
| Lessons | `courses/rhcsa/lessons/<competency-id>.md` | Markdown with frontmatter |
| Tasks | `courses/rhcsa/lab/tasks/<task-id>/` | `task.md`, `setup.sh`, `check.sh`, `reset.sh` |
| Speed cards | `courses/rhcsa/cards/<domain-id>.yaml` | YAML list (the domain comes from each card's competency) |
| Mock exams | `courses/rhcsa/exams/exam-a.yaml` plus tasks `qa-NN` | YAML |

Domain ids and competency ids are defined in `courses/rhcsa/course.json`. Use them exactly.

Working example to copy: `courses/rhcsa/lab/tasks/disk-lvm-01/`.

## The reader

Can log in to a Linux machine, move around with `cd` and `ls`, and edit a file. Is sitting EX200 on RHEL 10 within a month. Explain each concept in plain words before using it, say why a command works, and prefer the fastest method that survives a reboot. The exam has no internet: teach where the answer is in `man` pages and `/usr/share/doc`.

## The lab

- Three VMs running RHEL 10, Rocky Linux 10 or AlmaLinux 10 (the user chooses; write for all three): `cp1`, `w1`, `w2`. Hostnames resolve from every machine. The user logs in on `cp1` as `student`, has passwordless `sudo`, and can `ssh w1` / `ssh w2` from `cp1`. `root` has no password.
- `cp1` is where tasks are done unless a task says otherwise. `w1` is the second server (remote copies, ssh). `w2` is the file server: setups export NFS shares from it.
- Every VM has two empty 10 GB disks besides the system disk. Their device names differ between hypervisors (`/dev/sdb`, `/dev/vdb`, ...), so never write a device name in a task. Say "the first empty 10 GB disk" or "the second empty 10 GB disk" (in `lsblk` order) and use `spare_disk 1` / `spare_disk 2` in scripts.
- SELinux is enforcing. `firewalld` runs with the `public` zone and `ssh` allowed.
- The machines have internet access (the BaseOS and AppStream repositories of the system, Flathub).
- Installed by `prepare-nodes.sh` on all three: `firewalld`, `tuned`, `chrony`, `autofs`, `nfs-utils`, `flatpak`, `at`, `lvm2`, `dosfstools`, `policycoreutils-python-utils`, `setroubleshoot-server`, `tar`, `bzip2`, `man-pages`, `vim-enhanced`, `bash-completion`. Do not rely on anything else; if a task needs more, its `setup.sh` installs it.
- The same VMs may be shared with the RHCE Trainer app, whose tasks use the id prefixes `core-`, `cfg-`, `nav-`, `dev-`, `play-`, `role-`, `auto-`, `cont-`, `za-` and the paths `/opt/rhce`, `~/rhce` and `~/rhce-lab`. Never create or touch anything with those names.

## What a task must never do

- Reboot a machine, or need one, in `setup.sh`, `check.sh` or `reset.sh`. Check the configuration that makes a setting survive a reboot (`/etc/fstab`, `systemctl is-enabled`, `--permanent` firewall rules, files under `/etc`) as well as the running state.
- Lock out the lab user: no changes to `student`, its `sudo` rule, `sshd` on port 22, the `ssh` firewall service, the first network connection's address, or the `cp1`/`w1`/`w2` lines in `/etc/hosts`.
- Leave SELinux permissive or disabled after `reset.sh`.
- Use names another task uses. Every user, group, volume group, logical volume, mount point, file, unit, repository and firewall rule a task creates has a name that is unique across the course. Working files go under `/opt/rhcsa/<task-id>/`.

Topics that need the VM console (interrupting the boot, choosing a boot target at the GRUB menu) are taught in lessons. The one exception is `run-boot-01`, the root password reset: the user does the work on the hypervisor's console and reboots the machine themselves, the task says so and has `snapshot: true`, and its scripts still only use ssh and check the result afterwards. Do not add other console tasks, and never put one in a mock exam.

## Lessons

Frontmatter: `id` (equals the competency id), `title`, `domain`, `competency`, `order` (position inside the domain, 1-based), `minutes` (reading time, 15-30).

Sections, in this order: `## The idea`, one or more how-to sections with commands, `## Exam traps`, `## Find it on the system` (the `man` pages and files that hold the answer during the exam), `## Try it` (safe commands to run on the lab). 600-1100 words. Tables for symptom/cause/fix. Every command must be right for RHEL 10.

## Tasks

`task.md` frontmatter: `id` (equals the folder name), `title`, `domain`, `competency`, `host` (`cp1`, `w1` or `w2`: where the user is told to work), `minutes` (4-20), `difficulty` (1-3), `kind` (`build` or `troubleshoot`), `snapshot` (`true` only if a wrong step could leave a machine unreachable or unbootable: boot loader, default target, `/etc/fstab` on the system disk), `docs` (optional list of `label` + `url` on `docs.redhat.com`).

Body sections, exactly these headings:

- `## Task`: exam-style wording. State exact names, sizes, paths and values so the result can be checked. Do not give away the method. Say when something must survive a reboot.
- `## Hints`: 2-4 `### Hint` subsections, from gentle to nearly the answer.
- `## Checks`: a bullet list, one bullet per `check` line in `check.sh`, same order, same wording.
- `## Solution`: commands in fenced blocks, then a short "Why it works" paragraph.

Scripts (bash, LF line endings, start with `#!/usr/bin/env bash` then `source "$LAB_DIR/lib.sh"`):

- They run on `cp1` as root through `sudo rhcsa setup|check|reset <id>`.
- Helpers from `lab/lib.sh` (shared by every course):
  - `on_node <node> "<command>"` runs the command as root on that machine.
  - `wait_for <seconds> <command...>` retries until the command succeeds.
  - `check "<description>" <command...>` passes if the command exits 0.
  - `as_user "<command>"` runs it as the lab user from their home directory.
  - `spare_disk [n]` prints the n-th empty extra disk of the machine it runs on. For another machine: `on_node w1 'spare_disk 1'` does not work (the helper is not there); use `on_node w1 "lsblk -dn -o NAME,SIZE"` style commands instead and keep disk tasks on `cp1`.
  - `wipe_disk <device>` unmounts, removes LVM and wipes signatures on that disk.
  - `fstab_drop <text>` removes the `/etc/fstab` lines containing the text and reloads systemd.
- `setup.sh` runs with `bash -e` and must be safe to run twice. It first removes what an earlier run or attempt left (call the same clean-up as `reset.sh`), then creates the starting state.
- `check.sh` contains only `check` lines (plus variables). Each `check` line starts at column 0 with the word `check`, and its description matches the bullet in `task.md` word for word. Verify the outcome the task asked for, not the method. Never leave anything behind.
- `reset.sh` removes everything the task and the user created and repairs anything setup broke, on every machine concerned. It must succeed when nothing is there.
- Troubleshooting setups break exactly one thing (occasionally two for difficulty 3), in a way that has a single clear fix. Keep a backup of any file you alter at `/root/rhcsa-backup/<task-id>/` on the machine concerned so `reset.sh` can restore it.
- Disk tasks start by wiping the disk they use. Only one disk task is in progress at a time in practice; in the mock exam the storage tasks are told apart by disk (see below).

## Speed cards

One YAML list per domain file. Each card: `id` (`<competency>-cNN`), `competency`, `front` (what to produce from memory, one sentence), `back` (markdown, normally one fenced command). A card tests one thing that should take under 30 seconds.

## Mock exam tasks

Same format as tasks, ids `qa-01` upward. The exam is built like public practice exams: about 20 short tasks, each with one purpose, worded as an end state only (no tool, option or file name in `## Task`), spread over `cp1` and `w1`, opening with host name and repository. Nothing in it needs a reboot or the VM console. All setups of the exam run on the same machines, several at once, and all tasks are then solved in one sitting, so they must not interfere with each other: unique names everywhere, explicit UIDs and GIDs for every account a setup creates, and the disks are assigned. On `cp1`, the one disk task in the `storage` domain uses the first empty disk and the one disk task in the `filesystems` domain uses the second; no other exam task touches a disk. Each domain's tasks add up to 10 points and the exam to 100.

## One text for three systems

The lab runs on RHEL 10, Rocky Linux 10 or AlmaLinux 10, and the login is `student` on all of them. Nothing in a lesson, task, card or script may depend on which one it is:

- Never name one system as "the" system. Say "RHEL 10" for what the exam uses and "the lab machines" for ours.
- Never rely on a repository file name or id (`almalinux-baseos.repo`, `rocky.repo`, `redhat.repo`), on the CRB repository (its id differs on RHEL), or on EPEL. Use only packages from BaseOS and AppStream.
- Never delete or rewrite files in `/etc/yum.repos.d` that the task did not create itself. On RHEL, `redhat.repo` is managed by the subscription.
- Defaults that differ (the `pool` line in `/etc/chrony.conf`, the text of `/etc/os-release`, the image's own extra user) must not be assumed: match by pattern, or have setup write the starting state.
- Scripts read the login from `$LAB_USER`; texts call it `student`.

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler.

## Facts for RHEL 10 that differ from older study material

Checked against the EX200 objectives on redhat.com on 2026-12-09.

- The exam objectives no longer contain containers (podman), set-GID collaboration directories, MBR partitioning or "diagnose routine SELinux policy violations". Do not write tasks on them.
- New in the objectives: Flatpak repositories and packages, and systemd timer units next to `at` and `cron`.
- Partitions are GPT only. Use `parted` or `fdisk` (which handles GPT) or `gdisk`.
- Network configuration is NetworkManager keyfiles in `/etc/NetworkManager/system-connections/`; `ifcfg` files are gone. Use `nmcli`.
- Software is installed with `dnf` (DNF 4 on RHEL 10.0; write commands that work in both DNF 4 and 5). Repositories are `.repo` files in `/etc/yum.repos.d/`.
- Time service is `chronyd` (`/etc/chrony.conf`). Tuning is `tuned-adm`. Journals persist when `/var/log/journal` exists or `Storage=persistent` is set in `/etc/systemd/journald.conf`.

If you are not certain a command, option or file is right for RHEL 10, say so in a comment at the top of the task's `task.md` solution rather than guessing silently. Nothing in this course has been run on a real machine yet.
