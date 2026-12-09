---
id: cluster
title: Cluster and add-ons
---

This page ends with a working practice cluster and the `ckad` command on `cp1`. Pick the section that matches your lab.

## Reuse the CKA Trainer cluster

Your cluster already runs. You only add this app's tools next to the ones CKA Trainer installed. Nothing of that course is changed: this course keeps its files in `~/ckad-lab` (CKA Trainer uses `~/lab`), its command is `ckad` (not `cka`), and its tasks use their own namespaces.

1. In this app, open **Settings**, enter the same `cp1` target you use in CKA Trainer (for example `ubuntu@192.168.1.201`) under **Lab connection**, and press **Sync lab to cp1**. This copies the course's lab folder to `~/ckad-lab` on `cp1` and installs the `ckad` command. The command line does the same:

   ```powershell
   npm run sync-lab -- ckad ubuntu@IP_OF_CP1
   ```

2. On `cp1`, install what is missing (on a CKA Trainer cluster that is only `podman` and `jq`, for the container image tasks):

   ```bash
   sudo bash ~/ckad-lab/addons/install-addons.sh
   ```

3. Check:

   ```bash
   sudo ckad doctor
   ```

If the cluster is still on v1.36 because you have not done CKA Trainer's upgrade task yet, that is fine. Everything here works on v1.36 and v1.37.

Do not run a CKA task that breaks a node and a CKAD task at the same time. Finish and reset one before starting the other.

## Build a new cluster

For VMs made on the **Lab setup** page. Building a cluster with kubeadm is CKA content, not CKAD, so a script does it.

### 1. Copy the lab folder to cp1

If you used Automatic setup, this is already done. Otherwise, from PowerShell on this PC:

```powershell
npm run sync-lab -- ckad ubuntu@IP_OF_CP1
```

### 2. Build

On `cp1` (`ssh ubuntu@IP_OF_CP1`), as `ubuntu`, without `sudo`:

```bash
bash ~/ckad-lab/cluster/build-cluster.sh
```

It takes 10 to 15 minutes and is safe to run again if it stops halfway. What it does, on your behalf:

| Step | Where | What |
|---|---|---|
| Prepare | all three nodes | swap off, IP forwarding on, containerd with the systemd cgroup driver, then `kubeadm`, `kubelet` and `kubectl` v1.37 from `pkgs.k8s.io` |
| Control plane | `cp1` | `kubeadm init` with Pod network `10.244.0.0/16`, and a kubeconfig for `ubuntu` |
| Pod network | `cp1` | Calico, because it enforces NetworkPolicy, which the exam tests |
| Workers | `w1`, `w2` | `kubeadm join` |

It ends with `kubectl get nodes` showing three nodes `Ready`.

### 3. Add-ons

```bash
sudo bash ~/ckad-lab/addons/install-addons.sh
```

| Add-on | Why |
|---|---|
| metrics-server | `kubectl top` |
| local-path-provisioner | dynamic storage (StorageClass `local-path`) |
| Helm | exam content |
| Traefik | Ingress controller (IngressClass `traefik`) |
| podman, jq | building container images on `cp1`; `jq` is used by the checks |

### 4. Check, then snapshot

Open a new shell on `cp1` so the `k` alias and completion are loaded:

```bash
k get nodes
k top nodes
sudo ckad doctor
```

On the Proxmox host, or with the **Snapshots** box on the Lab setup page:

```bash
cd /root/ckad-lab && ./snap.sh save clean-cluster
```

## Using the lab

`ckad` prepares, checks and cleans up each task. Task pages run these for you when a lab connection is set in **Settings**; you can always type them on `cp1` instead.

```bash
sudo ckad setup dep-rolling-01     # prepare the task
sudo ckad check dep-rolling-01     # verify your work (-v shows why a check failed)
sudo ckad reset dep-rolling-01     # clean up
sudo ckad doctor                   # is the cluster healthy?
```

**Terminal** in the sidebar opens a shell on `cp1`, `w1` or `w2` inside the app.

After any change under `lab/` or `courses/ckad/lab/` on this PC, sync again (**Sync lab to cp1** in Settings, or `npm run sync-lab -- ckad ubuntu@IP_OF_CP1`).

## If something goes wrong

| Symptom | Cause and fix |
|---|---|
| `build-cluster.sh` says it cannot ssh to `w1` | Lab setup is not finished: `ssh w1` must work from `cp1` without a password |
| `kubeadm init` times out | Almost always the container runtime. `sudo systemctl status containerd`, then `sudo kubeadm reset -f` and run the script again |
| Nodes stay `NotReady` | `kubectl -n calico-system get pods -o wide`; the Calico images can take a few minutes to pull |
| `ckad doctor` reports podman fails for `ubuntu` | Log out of `cp1` and in again, then `podman info` as `ubuntu`. Re-run `sudo bash ~/ckad-lab/install.sh` |
| `kubectl top` shows no numbers | Wait a minute after installing metrics-server |
| You want to start over | Restore the snapshot `fresh-vms` and run the build again |
