---
id: exam-day
title: Exam day
---

Facts on this page come from Red Hat's [EX200 exam page](https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam), checked on 2026-12-09. Read it again before you book: rules change.

## The format

- **3 hours**, hands-on. You configure real RHEL 10 systems; there are no multiple-choice questions.
- **No internet.** The product documentation that ships with the system is there: `man` pages and `/usr/share/doc`. Notes, books and phones are not.
- **Everything must survive a reboot.** Work that is gone after a restart earns nothing.
- Red Hat publishes **neither the pass mark nor the number of tasks**. The mark candidates commonly report is 210 of 300 (70%). Do not plan around a count from a forum.

## The first ten minutes

1. Read **all** tasks before typing anything. Note which ones depend on each other (a repository before a package, a volume group before a logical volume) and which machine each belongs to.
2. If a task says you have no root password and must get into the system at boot, **do it first**: nothing else on that machine can be done without it.
3. Check the basics you will rely on: `hostname`, `ip a`, `lsblk`, `dnf repolist`. If the repositories are part of a task, do that task before any task that installs a package.

## Order of work

- Access first (root password, network, repositories), because other tasks need them.
- Then the short, certain ones: users, groups, sudo, cron, a script, firewall rules. They build your score and your calm.
- Storage in one block, slowly. Run `lsblk` before every command that names a device, and read the device name twice. A wrong disk costs more than any other mistake.
- SELinux and anything you are unsure of last, but leave time for them.

## Time

- 180 minutes. Aim to have a first pass through every task done after **120**.
- Leave a task that has not moved in 10 minutes. Write its number down and go on.
- Keep the **last 25 minutes** for the reboot test and for repairs.

## Finding the answer without the internet

- `man -k keyword` (the same as `apropos`) searches the one-line descriptions of all manual pages. If it finds nothing at all, build the index once with `sudo mandb`.
- Most pages end with an EXAMPLES section: in `less`, type `/EXAMPLES`. Good ones to know: `man nmcli-examples`, `man semanage-fcontext`, `man 5 crontab`, `man systemd.timer`, `man lvcreate`, `man dnf.conf`.
- `/usr/share/doc/<package>/` holds sample configuration files, for example for `chrony` and `autofs`.
- `command --help` and tab completion (`nmcli`, `firewall-cmd`, `systemctl`) are often faster than a manual page.

## Before you finish

Reboot each machine once while you still have time to fix what breaks. Before the reboot:

| Check | Command |
|---|---|
| `/etc/fstab` has no mistake | `sudo mount -a` and `sudo findmnt --verify` |
| Swap comes back | `sudo swapon -a`, then `swapon --show` |
| Services start at boot | `systemctl is-enabled NAME` (use `enable --now`) |
| Timers too | `systemctl list-timers` |
| Firewall rules are stored | `sudo firewall-cmd --permanent --list-all` matches `--list-all` |
| SELinux is enforcing | `getenforce` and `grep ^SELINUX= /etc/selinux/config` |
| Booleans are stored | `sudo semanage boolean -l` shows `(on , on)` |
| Network settings are in the profile | `nmcli connection show NAME` |

A bad line in `/etc/fstab` can stop the boot. Never reboot without `mount -a` first. After the reboot, look again: `findmnt`, `swapon --show`, `systemctl --failed`, `ip a`.

## Using the mock exam in this app

Mock exam A has 20 short tasks for 180 minutes and 100 points; 70 passes, by this app's own choice. Each task states the result that is wanted and leaves the method to you. Sit it once the lessons and practice tasks are done, in one go, with only `man` and `/usr/share/doc` to help.

- Reset any practice task you left set up, then start the exam. It prepares all tasks on the three machines at once.
- The tasks are spread over two machines: most are done on `cp1`, five on `w1` (each task names its machine). `w2` is only the file and time server; you do not log in to it.
- The first tasks of the mock exam are the host name and the package repository.
- The two disk tasks are kept apart by disk: one uses the first empty disk of `cp1`, the other the second. Do not swap them.
- Read all 20 tasks first, as you will on the day, and work in your own order.
- Checks look at the stored configuration because they cannot reboot the machines. One task is about running processes, which a reboot ends: if you rehearse the reboot test, finish and check that task before you reboot.
- Afterwards, read the solution of every task that lost points and redo it as a practice task the next day.

## The day before

Speed cards only. No new topics. Sleep.
