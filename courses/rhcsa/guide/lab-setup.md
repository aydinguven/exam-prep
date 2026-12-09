---
id: lab-setup
title: Lab setup
---

EX200 is hands-on, so you need real machines to practise on. This course uses three small VMs named `cp1`, `w1` and `w2` running Red Hat Enterprise Linux 10 or one of its free rebuilds, AlmaLinux 10 and Rocky Linux 10, which behave the same for everything the exam asks.

| VM | Used as | CPU | Memory | Disks |
|---|---|---|---|---|
| `cp1` | the server you work on | 2 vCPU | 4 GB | 30 GB system, two empty 10 GB |
| `w1` | a second server (ssh, copying files) | 2 vCPU | 4 GB | 30 GB system, two empty 10 GB |
| `w2` | a file server for the NFS tasks | 2 vCPU | 4 GB | 30 GB system, two empty 10 GB |

The names are the ones every course in this app uses for its three machines; they mean nothing more than "first, second, third".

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

   It asks for your Red Hat login. The app never sees it. Until this is done, **prepare-nodes.sh** on the next page stops and says that the machine has no repositories.

To change the system later, remove the lab VMs and the template under this page's removal box first: the template belongs to one system.

## Which way?

| You have | Do this |
|---|---|
| A Proxmox host, or Hyper-V on this PC | Use the **Automatic setup** box above. It fetches the cloud image of the system you chose, creates the three VMs with their extra disks, and connects the app to `cp1`. |
| VMware (vCenter or ESXi) | None of the three systems publishes a VMware image, so the app cannot create the VMs there. Create three VMs with one of them yourself, then choose **My own machines** in the box above. |
| Machines somewhere else | Choose **My own machines**. Each needs a RHEL 10 family system, a fixed address, a user with `sudo` without a password, this PC's ssh key, and two empty disks of about 10 GB besides the system disk. |
| The **RHCE Trainer** lab already running | Reuse it: the two courses are built to share the three VMs. Enter the same `cp1` address under **Settings**, then go to **Lab tools**. |

RHEL 10 and its rebuilds need a processor of the x86-64-v3 level (Intel Haswell or AMD Excavator, and newer). On Proxmox the VMs are created with CPU type `host`, which passes your processor through; on a much older machine they will not boot.

## Starting and stopping the lab

The bottom of the sidebar shows whether the lab VMs are running, with **Start lab** and **Shut down** buttons. Start the lab before you practise and shut it down when you are done. On **My own machines** the app cannot power the VMs; do that in your hypervisor.

## Snapshots are your safety net

A few tasks touch things that can leave a machine unreachable when they go wrong, such as `/etc/fstab` or the boot loader. Those tasks tell you to take a snapshot first. Use the **Snapshots** box at the top of this page.

| Name | When |
|---|---|
| `fresh-vms` | Taken by Automatic setup, right after the VMs are created. |
| `clean-lab` | After the next page, when the tools are installed. Your normal reset point. |

Practising how to get into a machine that does not boot (interrupting the boot to reset the root password) is part of the exam and cannot be done over ssh: do it on the VM's console in your hypervisor, with a snapshot to fall back on. The lesson "Boot, targets and getting into a system at boot" walks through it, and the task `run-boot-01` checks the result.

## Nothing here has been run on a real machine yet

The lab was written from the projects' documentation and has not been tried end to end on any of the three systems. If Automatic setup fails, the Check step and the log it shows are the place to start.

Next: **Lab tools**.
