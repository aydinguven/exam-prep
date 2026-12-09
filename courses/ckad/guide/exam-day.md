---
id: exam-day
title: Exam day
---

Facts on this page come from the Linux Foundation's candidate pages, checked on 2026-12-07. Read the current versions yourself before the exam: rules change.

## The format

- **2 hours**, **15 to 20 tasks**, all in a terminal. **66%** passes.
- Kubernetes **v1.37**.
- Tasks are scored on the end state of the cluster, so finish and verify each one. The mock exams here score each check separately; treat that as practice feedback, not as a statement of how the real exam awards points.
- Remote proctored through the PSI Secure Browser. You work inside a remote Linux desktop.

## How the environment works

- Every task names a host. You `ssh` to it, do the work, and **`exit` back** before the next task. Nested ssh is not supported, so forgetting to exit leaves you working on the wrong machine.
- On the hosts: `kubectl` with the `k` alias and completion, `helm`, `docker` and `podman` where a task needs them, `yq`, `curl`, `wget`, `man`. Root is `sudo -i`.
- Do not reboot the base node.
- Copy and paste in the terminal is **Ctrl+Shift+C** and **Ctrl+Shift+V**. Ctrl+W closes things in a browser, so avoid it: in the terminal use Ctrl+Alt+W to delete a word.
- One monitor only. A larger screen helps; the remote desktop is cramped on a laptop.

## Documentation you may open

Inside the exam browser only:

- kubernetes.io/docs and kubernetes.io/blog
- helm.sh/docs

A task may add a link to the documentation of a tool it needs in its Quick Reference box. The Gateway API site is open in the CKA exam only.

You may use the search on kubernetes.io, but may not follow results that lead to other sites. The lessons in this app link the exact page for each topic: practise finding YAML examples there, because typing a NetworkPolicy, a probe or a securityContext from nothing costs minutes.

## The first minute on each host

The alias and completion are already there. Add what saves you time:

```bash
export do="--dry-run=client -o yaml"
export now="--force --grace-period=0"
```

Then `k run web --image=nginx:1.27 $do > pod.yaml` and `k delete pod web $now`.

And once, in `~/.vimrc`, if YAML indentation fights you:

```text
set expandtab tabstop=2 shiftwidth=2
```

## For every task

1. Read the whole task. Note the **host**, the **namespace** and the exact **names**.
2. `ssh` to the host it names.
3. Set the namespace if the task has one: `k config set-context --current --namespace=NAME`. Wrong-namespace work earns nothing.
4. Prefer imperative commands. Generate YAML with `$do` and edit, instead of writing it by hand.
5. **Verify** before moving on: `k get`, `k describe`, or a quick test Pod. Most lost points come from work that was never checked.
6. `exit`.

## Time

- 120 minutes over about 17 tasks is **7 minutes each**.
- Do a first pass in order, but leave any task that is not moving after 5 or 6 minutes. Flag it and go on.
- Tasks carry different weights, shown with each task. A 2% task that fights back is the first one to leave for later.
- Start slow things early: an image build or a rollout can run while you read the next step, but do not switch host mid-task.
- Keep the last 10 minutes for flagged tasks and for re-checking namespaces.

## Mistakes that cost the most

| Mistake | Habit that prevents it |
|---|---|
| Working on the wrong host | Look at the prompt before every command; `exit` after every task |
| Right object, wrong namespace | Set the namespace first, check with `k get -n` at the end |
| A name with a typo | Copy names from the task text, do not retype |
| Wrote the manifest, never applied it | End every task with `k get` on the object you were asked for |
| Changed the file the task gave you, when it said to leave it | Read which objects and files may be changed before touching anything |
| A Pod field that cannot be edited in place | `k replace --force -f pod.yaml`, or edit the Deployment instead of its Pod |
| Updated a ConfigMap or Secret, the app still shows the old value | Env vars are read at start: `k rollout restart deploy/NAME` |
| Built the image but under the wrong name or tag | Copy name:tag from the task; check with `podman images` |
| Helm release in the wrong namespace | Always pass `-n`; check with `helm list -A` |
| Fixed a Deployment by editing its Pod | Pods are replaced: change the Deployment's template |

## The week before

- Run the system check from the Linux Foundation portal on the machine and network you will use.
- Read the candidate handbook and the "Important Instructions" page for CKAD.
- Clear your desk: the proctor asks to see the room.
- Have your ID ready, with the name matching your registration exactly.
- Sit one mock exam at the same time of day as your booking.

## The day before

Speed cards only. No new topics. Sleep.
