---
id: lab-setup
title: Lab setup
---

The exam is hands-on, so you need a real cluster to practise on: three nodes named `cp1` (control plane), `w1` and `w2` (workers). The CKAD does not test building a cluster, so this app builds it for you. You only choose where it runs.

## Which way?

| You have | Do this |
|---|---|
| The **CKA Trainer** lab already running (`cp1`, `w1`, `w2`) | Reuse it. Go to **Cluster and add-ons**, section "Reuse the CKA Trainer cluster". From this page you only need "Starting and stopping the lab" below, and only if you want the app to power the VMs. |
| A Proxmox host and no lab yet | Create three VMs with the **Automatic setup** box above, or by hand with the steps below. |

Reusing is the better choice if the CKA lab exists: a second set of three VMs needs another 12 GB of memory. The two courses are built to share one cluster. Their task ids, namespaces, commands (`cka` and `ckad`) and folders on `cp1` are all different, and this app's add-on installer leaves everything that is already installed alone.

If you do create separate VMs while the CKA lab also exists, this app uses its own VM ids (`9010`, `211` to `213`), its own addresses and its own folder on the Proxmox host (`/root/ckad-lab`), so the two labs cannot be mixed up. Stop the CKA VMs first if the host does not have memory for both.

## Starting and stopping the lab

The bottom of the sidebar shows whether the lab VMs are running, with **Start lab** and **Shut down** buttons. Start the lab before you practise and shut it down when you are done; task pages and mock exams also offer **Start lab** when the VMs are off. The same buttons, with their full output, are in the **Power** box on this page.

- **Start lab** starts `cp1`, `w1` and `w2` on the Proxmox host, then logs in to `cp1` and waits until every node is Ready and its kubelet is reporting again, which takes a few minutes.
- **Shut down** asks each VM to shut down cleanly and only forces it off if it has not stopped after two minutes. Kubernetes comes back on its own at the next start.
- Only VMs named `cp1`, `w1` and `w2` at the VM ids set in **Automatic setup** are touched; any other VM at those ids is skipped.

It needs the app running with `npm run dev` and this PC's ssh key accepted by `root` on the Proxmox host. To power the **CKA Trainer** lab from this app, fill in **Automatic setup** with that lab's values instead of creating VMs: the Proxmox host, gateway, DNS and the three addresses, and under "Storage, bridge and VM ids" the ids of its VMs (`201`, `202` and `203` unless you changed them). Do not press **Create the lab**. Once the host has answered, the sidebar shows the VMs' state. The **Snapshots** and **Remove lab VMs** boxes on this page then also act on the CKA lab's VMs, so keep taking snapshots in CKA Trainer as before.

After a power cut, Proxmox does not start the VMs again unless they have "Start at boot" set. **Start lab** does it for you.

## New VMs on Proxmox

| VM | Role | CPU | Memory | Disk |
|---|---|---|---|---|
| `cp1` | control plane | 2 vCPU | 4 GB | 30 GB |
| `w1` | worker | 2 vCPU | 4 GB | 30 GB |
| `w2` | worker | 2 vCPU | 4 GB | 30 GB |

These are full VMs, not LXC containers: Kubernetes needs its own kernel settings.

The **Automatic setup** box above does everything in this section for you: it checks the Proxmox host, creates the VMs, takes the first snapshot and connects the app to `cp1`. Its done marks come from asking the Proxmox host what exists, so they stay right after a rollback or from another browser. Once the VMs exist, the same box lists your snapshots with buttons to save, restore and delete them, and **Remove lab VMs** clears away a half-made VM or the whole lab. It needs the app running with `npm run dev`, and this PC's ssh key accepted by `root` on the Proxmox host (the first check tells you how if it is not). If you made a lab-only key for CKA Trainer (`~/.ssh/cka_lab`), this app uses it too.

The steps below do the same by hand.

### 1. Pick three free IP addresses

Choose three addresses on your LAN that your router's DHCP will not hand out and that no other machine uses (for example `192.168.1.211` to `.213`), and note your gateway address. You need them in step 3.

### 2. Send your ssh key and the scripts to Proxmox

In PowerShell on this PC. If the first command says the file does not exist, create a key first with `ssh-keygen -t ed25519` and accept the defaults.

```powershell
Get-Content $env:USERPROFILE\.ssh\id_ed25519.pub
```

Then, replacing `PROXMOX` with your Proxmox host's address:

```powershell
ssh root@PROXMOX "mkdir -p /root/ckad-lab"
```

```powershell
scp $env:USERPROFILE\.ssh\id_ed25519.pub root@PROXMOX:/root/ckad-lab/my-pc.pub
```

```powershell
npm run assemble-lab -- ckad
```

```powershell
scp E:\Projects\exam-prep\build\lab\ckad\proxmox\create-lab.sh E:\Projects\exam-prep\build\lab\ckad\proxmox\snap.sh root@PROXMOX:/root/ckad-lab/
```

### 3. Set your network and create the VMs

On the Proxmox host (`ssh root@PROXMOX`):

```bash
cd /root/ckad-lab
sed -i 's/\r$//' *.sh && chmod +x *.sh
nano create-lab.sh
```

Edit the block marked **Settings** at the top:

- `GATEWAY`, `DNS`, `IP_CP1`, `IP_W1`, `IP_W2`: from step 1.
- `STORAGE`: the storage that holds VM disks. `pvesm status` lists yours; `local-lvm` is the default on most installs.
- `BRIDGE`: normally `vmbr0`.
- VM ids `9010`, `211`, `212`, `213` must be free. Change them if not (and the `VMS=` line in `snap.sh` to match).

If you used Automatic setup before, its answers are in `/root/ckad-lab/lab.conf` and override this block. Delete that file to go back to editing the script.

Then:

```bash
bash create-lab.sh
```

It downloads the Ubuntu cloud image (about 600 MB), makes a template, clones the three VMs, and waits until they answer. It also sets up names so every node can reach the others as `cp1`, `w1` and `w2`, the same way exam tasks tell you to `ssh` to a host.

### 4. Check, then take your first snapshot

From this PC:

```powershell
ssh ubuntu@IP_OF_CP1
```

Inside, `ssh w1` and `ssh w2` should both work without a password. `exit` back each time.

On the Proxmox host:

```bash
cd /root/ckad-lab && ./snap.sh save fresh-vms
```

## Snapshots are your safety net

CKAD tasks stay inside namespaces and do not damage nodes, so you will rarely need a rollback. It is still the fastest way out if the cluster ends up in a state you do not understand. Use the **Snapshots** box at the top of this page, or on the Proxmox host:

```bash
./snap.sh list
./snap.sh save before-experiment
./snap.sh restore clean-cluster
./snap.sh delete before-experiment
```

`restore` rolls all three VMs back together and starts them. Give the cluster a minute or two afterwards.

| Name | When |
|---|---|
| `fresh-vms` | Now. Lets you redo the cluster build. |
| `clean-cluster` | After the next page, when the cluster and add-ons are up. Your normal reset point. |

On a cluster shared with CKA Trainer, keep using that course's snapshots: they cover the same three VMs.

## If something goes wrong

| Problem | What to check |
|---|---|
| Script stops at "did not come up" | Wrong gateway or an address already in use. Open the VM console in the Proxmox web UI and look at the boot messages. Fix the settings, remove the three VMs (**Remove lab VMs** above, or `qm stop 211; qm destroy 211`, same for 212 and 213) and run the script again. |
| `storage does not support content type` | Set `STORAGE` to one that holds VM disks (`pvesm status`). |
| `ssh` asks for a password | The key in `/root/ckad-lab/my-pc.pub` is not the one this PC uses. Copy it again, remove the VMs and re-run. |

Next: **Cluster and add-ons**.
