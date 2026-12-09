---
id: lab-setup
title: Lab setup on Proxmox
---

The exam is hands-on, so you need a real cluster to practise on. This page creates three Ubuntu 24.04 virtual machines on your Proxmox host. You then build Kubernetes on them yourself with kubeadm (next page), because installing a cluster is exam content.

| VM | Role | CPU | Memory | Disk |
|---|---|---|---|---|
| `cp1` | control plane | 2 vCPU | 4 GB | 30 GB |
| `w1` | worker | 2 vCPU | 4 GB | 30 GB |
| `w2` | worker | 2 vCPU | 4 GB | 30 GB |

That is 12 GB of your host's 24 GB. The six virtual CPUs share your four cores, which is fine for a lab. These are full VMs, not LXC containers: kubeadm needs its own kernel settings, and the exam nodes are real machines.

The **Automatic setup** box above does everything on this page for you: it checks the Proxmox host, creates the VMs, takes the first snapshot and connects the app to `cp1`. Its done marks come from asking the Proxmox host what exists, so they stay right after a rollback or from another browser. Once the VMs exist, the same page lists your snapshots with buttons to save, restore and delete them, and **Remove lab VMs** clears away a half-made VM or the whole lab. It needs the app running with `npm run dev`, and this PC's ssh key accepted by `root` on the Proxmox host (the first check tells you how if it is not). The steps below do the same by hand.

## 1. Pick three free IP addresses

Choose three addresses on your LAN that your router's DHCP will not hand out (for example `192.168.1.201` to `.203`), and note your gateway address. You need them in step 3.

## 2. Send your ssh key and the scripts to Proxmox

In PowerShell on this PC. If the first command says the file does not exist, create a key first with `ssh-keygen -t ed25519` and accept the defaults.

```powershell
Get-Content $env:USERPROFILE\.ssh\id_ed25519.pub
```

Then, replacing `PROXMOX` with your Proxmox host's address:

```powershell
ssh root@PROXMOX "mkdir -p /root/cka-lab"
```

```powershell
scp $env:USERPROFILE\.ssh\id_ed25519.pub root@PROXMOX:/root/cka-lab/my-pc.pub
```

```powershell
npm run assemble-lab -- cka
```

```powershell
scp E:\Projects\exam-prep\build\lab\cka\proxmox\create-lab.sh E:\Projects\exam-prep\build\lab\cka\proxmox\snap.sh root@PROXMOX:/root/cka-lab/
```

## 3. Set your network and create the VMs

On the Proxmox host (`ssh root@PROXMOX`):

```bash
cd /root/cka-lab
sed -i 's/\r$//' *.sh && chmod +x *.sh
nano create-lab.sh
```

Edit the block marked **Settings** at the top:

- `GATEWAY`, `DNS`, `IP_CP1`, `IP_W1`, `IP_W2`: from step 1.
- `STORAGE`: the storage that holds VM disks. `pvesm status` lists yours; `local-lvm` is the default on most installs.
- `BRIDGE`: normally `vmbr0`.
- VM ids `9000`, `201`, `202`, `203` must be free. Change them if not (and the `VMS=` line in `snap.sh` to match).

If you used Automatic setup before, its answers are in `/root/cka-lab/lab.conf` and override this block. Delete that file to go back to editing the script.

Then:

```bash
bash create-lab.sh
```

It downloads the Ubuntu cloud image (about 600 MB), makes a template, clones the three VMs, and waits until they answer. It also sets up names so every node can reach the others as `cp1`, `w1` and `w2`, the same way exam tasks tell you to `ssh` to a host.

## 4. Check, then take your first snapshot

From this PC:

```powershell
ssh ubuntu@IP_OF_CP1
```

Inside, `ssh w1` and `ssh w2` should both work without a password. `exit` back each time.

On the Proxmox host:

```bash
cd /root/cka-lab && ./snap.sh save fresh-vms
```

## Starting and stopping the lab

Once the VMs exist, the bottom of the sidebar shows whether they are running, with **Start lab** and **Shut down** buttons. Start the lab before you practise and shut it down when you are done; task pages and mock exams also offer **Start lab** when the VMs are off. The same buttons, with their full output, are in the **Power** box on this page.

- **Start lab** starts `cp1`, `w1` and `w2` on the Proxmox host, then logs in to `cp1` and waits until every node is Ready and its kubelet is reporting again, which takes a few minutes. Before you have built the cluster there is nothing to wait for, so it stops once `cp1` answers.
- **Shut down** asks each VM to shut down cleanly and only forces it off if it has not stopped after two minutes. Kubernetes comes back on its own at the next start.
- Only VMs named `cp1`, `w1` and `w2` at the VM ids set in **Automatic setup** are touched; any other VM at those ids is skipped.
- A node that was not Ready before the shutdown stays NotReady after the start, and the wait ends with an error after five minutes listing the nodes. That is expected halfway through building the cluster (before the Pod network is installed) or in the middle of a task that broke a node on purpose: finish the build or the task, reset the task, or restore a snapshot.

It needs the app running with `npm run dev` and this PC's ssh key accepted by `root` on the Proxmox host. If you created the VMs by hand, fill in **Automatic setup** with your values (Proxmox host, network, and the VM ids under "Storage, bridge and VM ids") without pressing **Create the lab**; the sidebar then shows the VMs' state.

After a power cut, Proxmox does not start the VMs again unless they have "Start at boot" set. **Start lab** does it for you.

## Snapshots are your safety net

Many tasks break the cluster on purpose. If you ever get lost, roll back instead of debugging for an hour. Use the **Snapshots** box at the top of this page, or on the Proxmox host:

```bash
./snap.sh list
./snap.sh save before-upgrade
./snap.sh restore clean-cluster
./snap.sh delete before-upgrade
```

`restore` rolls all three VMs back together and starts them. Give the cluster a minute or two afterwards. Tasks that need a snapshot say so at the top.

Snapshots you will take along the way:

| Name | When |
|---|---|
| `fresh-vms` | Now. Lets you redo the cluster build from scratch for practice. |
| `clean-cluster` | After the next page, when the cluster and add-ons are up. Your normal reset point. |
| `clean-137` | After the upgrade task, so you practise on the exam version. |

## If something goes wrong

| Problem | What to check |
|---|---|
| Script stops at "did not come up" | Wrong gateway or an address already in use. Open the VM console in the Proxmox web UI and look at the boot messages. Fix the settings, delete the three VMs (`qm stop 201; qm destroy 201`, same for 202 and 203) and run the script again. |
| `storage does not support content type` | Set `STORAGE` to one that holds VM disks (`pvesm status`). |
| `ssh` asks for a password | The key in `/root/cka-lab/my-pc.pub` is not the one this PC uses. Copy it again, destroy the VMs and re-run. |

Next: **Build the cluster**.
