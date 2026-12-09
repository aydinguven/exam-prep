---
id: lab-tools
title: Lab tools
---

This page ends with the `rhcsa` command on `cp1` and the three machines ready for the tasks.

## 1. Copy the lab to cp1

In this app, open **Settings**, check the `cp1` target under **Lab connection** (for example `student@192.168.1.221`), and press **Sync lab to cp1**. This copies the course's lab folder to `~/rhcsa-lab` on `cp1` and installs the `rhcsa` command. The command line does the same:

```powershell
npm run sync-lab -- rhcsa student@IP_OF_CP1
```

## 2. Install what the tasks rely on

On `cp1` (the **Terminal** button in the sidebar opens a shell there):

```bash
sudo bash ~/rhcsa-lab/prepare-nodes.sh
```

It installs a handful of packages on all three machines (firewalld, tuned, chrony, autofs, the NFS and LVM tools, Flatpak, `at`, the SELinux management tools, the manual pages) and turns the firewall on with `ssh` allowed. It needs internet access from the VMs and is safe to run again.

## 3. Check

```bash
sudo rhcsa doctor
```

Every line should say `OK`. Then take a snapshot named `clean-lab` in **Lab setup**.

## How tasks work

Each task page has three buttons that run on `cp1`:

| Button | Command | What it does |
|---|---|---|
| Set up | `sudo rhcsa setup <task>` | Prepares the starting state. Some setups break something on purpose. |
| Check | `sudo rhcsa check <task>` | Looks at the result and says which points passed. |
| Reset | `sudo rhcsa reset <task>` | Removes what the task created and repairs what it broke. |

Reset a task before you start another one, above all a storage task: they share the two empty disks.

The exam grades what is true after a reboot. The checks cannot reboot your machine, so they look at the configuration that makes a change permanent (`/etc/fstab`, enabled services, permanent firewall rules). Rebooting `cp1` yourself before pressing Check is good practice: `sudo systemctl reboot`, wait a minute, and the terminal reconnects.

## Sharing the VMs with RHCE Trainer

Both courses can live on the same three machines. Their commands (`rhcsa`, `rhce`), folders and task names are all different. Each has its own preparation script; run both.
