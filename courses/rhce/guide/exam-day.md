---
id: exam-day
title: Exam day
---

Read the current [EX294 exam page](https://www.redhat.com/en/services/training/ex294-red-hat-certified-engineer-rhce-exam-red-hat-enterprise-linux) yourself before the exam: rules change.

## What is known, and what is not

- **4 hours**, hands-on. You get several systems and write automation for them. There is **no internet**.
- Your playbooks are graded by **running them against freshly installed systems**. What counts is the state they produce there, not what your practice machines look like after an afternoon of trial and error.
- Results must **persist after a reboot**: services enabled, firewall rules permanent, mounts in `/etc/fstab`.
- The objectives name both `ansible-navigator` and `ansible-playbook`, basic Git, and VS Code.
- Red Hat publishes **neither the pass mark nor the number of tasks nor the product versions** on the exam page. 210 of 300 points is the commonly reported mark. RHEL 10 with ansible-core 2.16 is taken from the matching course, AU294, and is what this app teaches.
- Since May 2026, passing EX294 alone makes you a "Red Hat Certified Advanced System Administrator in Ansible". Together with RHCSA it makes you a "Red Hat Certified Engineer in Ansible".

## A time plan

| Minutes | What |
|---|---|
| 0-15 | Read every task. Mark the ones that others depend on. |
| 15-35 | `ansible.cfg`, inventory, navigator settings. Prove them with an ad hoc command. |
| 35-200 | The tasks, easiest first. Leave a task after 20 minutes without progress. |
| 200-240 | Run every playbook again from the top. Fix what breaks. |

## Read everything first

Assume that tasks can build on each other: a later task may use a group, a variable or a role that an earlier task defines. While reading, write down every name the tasks give: files, directories, groups, variables, users. Use exactly those.

## Configuration and inventory come first

Everything depends on `ansible.cfg` and the inventory. With a wrong `remote_user`, a missing `become`, or a host in the wrong group, no playbook works. So:

```bash
ansible --version | grep 'config file'
ansible-inventory --graph
ansible all -m ansible.builtin.ping
ansible all -a id
```

The first line must show the file in your working directory, the last must print `uid=0(root)` for every host. Do not write a single playbook before that.

## For every playbook

```bash
ansible-playbook --syntax-check site.yml
ansible-playbook site.yml
ansible-playbook site.yml
```

Run it twice. The second run must show `changed=0`: a task that changes something every time is not describing a state. Run at least one playbook with `ansible-navigator run` as well, so you know your navigator settings work.

A playbook that only works because of something you did by hand (a package installed with `dnf`, a directory made with `mkdir`) fails on a fresh system. Put every step in the playbook.

## The documentation is on the machine

There is no internet, so practise now with what will be there:

```bash
ansible-doc -l | grep -i firewall
ansible-doc ansible.posix.firewalld
ansible-doc -t keyword block
ansible-navigator doc ansible.builtin.user -m stdout
```

The `EXAMPLES` section at the end of every module page is the fastest way to a working task. Copy it and adjust it. For settings, `ansible-config init --disabled` and `ansible-navigator settings --sample` print commented examples.

## Vault and other files

Put vault password files, key files and variable files exactly where the task says, under exactly that name. Assume the grading run looks only there: a password file in your home directory when the task names another place may mean a playbook that cannot decrypt anything.

## Test from a clean state

If time allows, undo what a playbook did (remove the package, delete the user, unmount) and run it again from nothing. That is the closest you get to the grading run. Check persistence without rebooting: `systemctl is-enabled`, `firewall-cmd --permanent --list-all`, `findmnt --verify`.

If you use Git in a task, finish with `git status` and `git log`: work that is not committed and pushed is not there.

## Using the mock exam in this app

Mock exam A has 17 short tasks and 240 minutes, weighted like the course domains. All of them are solved in one project directory, `/home/student/rhce/exam-a` on `cp1`, the way public EX294 practice exams are built. Task 1 creates `ansible.cfg` and the inventory there (groups `dev`, `test`, `prod`, `balancers` and `webservers`), and every other task depends on those two files, so do task 1 first and prove it with `ansible all -a id`. Later tasks also build on earlier ones: the role installed in task 9 is applied in task 10, and the vault file from task 12 supplies the passwords in task 13. `cp1` is the control node and, through the groups `dev` and `balancers`, a managed host as well.

Start the exam once, work through all tasks in one sitting without the hints and solutions, and use only `ansible-doc` and the man pages. The exam sets up all tasks at once on the three lab machines and scores each check separately: the syntax checks run in the project directory with your own `ansible.cfg` and inventory, while the state of the hosts is judged on its own. Treat the score as practice feedback, not as a statement of how Red Hat awards points. 70 percent passes here, which matches the commonly reported mark. Afterwards, read the solution of every task you lost points on and redo it the next day from an empty project directory.
