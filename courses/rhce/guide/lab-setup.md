---
id: lab-setup
title: Lab setup
---

EX294 is hands-on: you write playbooks on a control node and they are graded by what they do to other machines. This course uses three small VMs running Red Hat Enterprise Linux 10 or one of its free rebuilds, AlmaLinux 10 and Rocky Linux 10. When this course reuses the RHCSA lab, it runs on whatever system that lab has.

| VM | Role | CPU | Memory | Disks |
|---|---|---|---|---|
| `cp1` | control node: Ansible is installed here and you work here | 2 vCPU | 4 GB | 30 GB system, two empty 10 GB |
| `w1` | managed node | 2 vCPU | 4 GB | 30 GB system, two empty 10 GB |
| `w2` | managed node | 2 vCPU | 4 GB | 30 GB system, two empty 10 GB |

The exam gives you more managed nodes than two. Two are enough to practise everything it asks: groups, per-host differences and playbooks that must leave some hosts alone.

## Which system?

The lab runs on any of three systems. Choose one under **System** in the Automatic setup box; all three VMs get the same.

| System | What to know |
|---|---|
| AlmaLinux 10 | The default. Free, built from the same sources as RHEL 10. The app downloads the image itself. |
| Rocky Linux 10 | The same in every way that matters here. The app downloads the image itself. |
| Red Hat Enterprise Linux 10 | The system of the exam itself. Red Hat offers no public download and its packages need a subscription, so there are two extra steps (below). |

On every one of them the lab creates the same login, `student`, with `sudo` without a password. The lessons and tasks name no system: where the three differ (the name of a repository file, the default time servers), the text says so.

### The two extra steps for RHEL

1. **The image.** Download the RHEL 10 KVM guest image (a `.qcow2` file) from your Red Hat account, and put it where the VMs are created: on the Proxmox host, or on this PC for Hyper-V. Enter its full path in the **image** field that appears when you choose RHEL.
2. **The subscription.** A fresh RHEL machine has no package repositories until it is registered. After the VMs exist, on each of the three:

   ```bash
   sudo subscription-manager register
   ```

   It asks for your Red Hat login. The app never sees it. Until this is done, **prepare-control-node.sh** on the next page stops and says that the machine has no repositories.

To change the system later, remove the lab VMs and the template under this page's removal box first: the template belongs to one system.

## Which way?

| You have | Do this |
|---|---|
| The **RHCSA Trainer** lab already running | Reuse it. Open **Settings**, enter the same `cp1` target you use in RHCSA Trainer, then go to **Control node**. From this page you only need the power buttons, and only if you want this app to start the VMs: fill in **Automatic setup** with that lab's values (addresses, and its VM ids `221` to `223` on Proxmox) and do not press Create. |
| A Proxmox host, or Hyper-V on this PC, and no lab yet | Use the **Automatic setup** box above. It fetches the cloud image of the system you chose, creates the three VMs with their extra disks, and connects the app to `cp1`. |
| VMware (vCenter or ESXi) | None of the three systems publishes a VMware image, so the app cannot create the VMs there. Create three VMs with one of them yourself, then choose **My own machines**. |
| Machines somewhere else | Choose **My own machines**. Each needs a RHEL 10 family system, a fixed address, a user with `sudo` without a password, this PC's ssh key, and two empty disks of about 10 GB besides the system disk. |

Reusing is the better choice when the RHCSA lab exists: a second set of VMs needs another 12 GB of memory, and the two courses are built to share. Their commands, folders and task names are all different.

RHEL 10 and its rebuilds need a processor of the x86-64-v3 level (Intel Haswell or AMD Excavator, and newer).

## Starting and stopping the lab

The bottom of the sidebar shows whether the lab VMs are running, with **Start lab** and **Shut down** buttons. On **My own machines** the app cannot power the VMs; do that in your hypervisor.

## Snapshots

Playbooks change the managed nodes, and every task has a Reset button that undoes its changes. A snapshot is still the fastest way back when a node ends up in a state you do not understand. Use the **Snapshots** box at the top of this page.

| Name | When |
|---|---|
| `fresh-vms` | Taken by Automatic setup, right after the VMs are created. |
| `clean-lab` | After the next page, when the control node is ready. Your normal reset point. |

On VMs shared with RHCSA Trainer, keep using that course's snapshots: they cover the same three VMs.

## Nothing here has been run on a real machine yet

The lab was written from the projects' documentation and has not been tried end to end on any of the three systems. If Automatic setup fails, the Check step and the log it shows are the place to start.

Next: **Control node**.
