---
id: f-linux-01
title: Collect facts from a worker node
domain: foundations
competency: f-linux
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Debugging Kubernetes nodes with crictl
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
---

## Task

Nothing is broken in this task. Find three facts on worker node `w1` (reach it with `ssh w1`) and record them on `cp1` in the directory `/opt/cka/f-linux-01/`, which exists and is writable by you. Each file contains one value and nothing else.

1. `kubelet-pid.txt`: the main process ID (PID) of the `kubelet` service on `w1`.
2. `kube-proxy-id.txt`: the container ID of the running `kube-proxy` container on `w1`, as the container runtime reports it. The first 12 characters or more are enough.
3. `ticket.txt`: a systemd service named `cka-f-linux-01` on `w1` wrote a ticket code of the form `TK-xxxxxxxx` to its log when it started. Record that code.

Do not restart anything on `w1`.

## Hints

### Hint

Three tools, one per fact: `systemctl status <service>` shows a `Main PID` line, `crictl ps` lists the containers the runtime is running, and `journalctl -u <service>` shows what a service logged. `crictl` and `journalctl` need `sudo`.

### Hint

On `w1`: `systemctl status kubelet --no-pager`, `sudo crictl ps | grep kube-proxy` (the ID is the first column), `sudo journalctl -u cka-f-linux-01 --no-pager`.

### Hint

The files live on `cp1`, not on `w1`. Either note the values, `exit`, and write them with `echo <value> > /opt/cka/f-linux-01/<file>`, or run the command over ssh from `cp1` and redirect locally: `ssh w1 "systemctl show kubelet -p MainPID --value" > /opt/cka/f-linux-01/kubelet-pid.txt`.

## Checks

- kubelet-pid.txt contains the main PID of the kubelet service on w1
- kube-proxy-id.txt contains the ID of the running kube-proxy container on w1
- ticket.txt contains the ticket code logged by the service cka-f-linux-01 on w1

## Solution

```bash
ssh w1

systemctl status kubelet --no-pager          # line "Main PID: 812 (kubelet)"
sudo crictl ps | grep kube-proxy             # first column, e.g. 3f9c1a7b2d4e6
sudo journalctl -u cka-f-linux-01 --no-pager # "... ticket code: TK-1a2b3c4d"

exit                                         # back on cp1

echo 812            > /opt/cka/f-linux-01/kubelet-pid.txt
echo 3f9c1a7b2d4e6  > /opt/cka/f-linux-01/kube-proxy-id.txt
echo TK-1a2b3c4d    > /opt/cka/f-linux-01/ticket.txt
```

The values above are examples; yours differ. The same without leaving `cp1`:

```bash
cd /opt/cka/f-linux-01
ssh w1 "systemctl show kubelet -p MainPID --value" > kubelet-pid.txt
ssh w1 "sudo crictl ps --name kube-proxy -q" > kube-proxy-id.txt
ssh w1 "sudo journalctl -u cka-f-linux-01 --no-pager" | grep -o 'TK-[0-9a-f]*' | tail -n 1 > ticket.txt
```

Why it works: the kubelet is a systemd service, so systemd knows its main process and `systemctl status` (or `systemctl show -p MainPID`) reports it. kube-proxy is not a service but a container started by the kubelet, so the place to ask is the container runtime, through `crictl`. Anything a systemd service prints ends up in the journal, where `journalctl -u <unit>` filters it by service. These three commands are the first moves of every node troubleshooting task. Redirection (`>`) in an `ssh w1 "..." > file` command is done by your shell on `cp1`, which is why the file lands on `cp1`.
