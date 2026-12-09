---
id: ts-logs-02
title: A Pod that starts, runs for a while and crashes
domain: troubleshooting
competency: ts-logs
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
---

## Task

In namespace `ts-logs-02` the Pod of Deployment `billing` restarts again and again. Each new container looks healthy at first and then dies.

Find the reason in the container's output and fix the Deployment so that the application stays up.

Rules:

- The application's settings live in ConfigMap `billing-config`. Do not change the ConfigMap and do not hard-code its values in the Deployment.
- Do not change the image or the command.

When you finish, the Deployment must have 1 ready replica and the application must have logged that it connected to its database.

## Hints

### Hint

Look at `kubectl -n ts-logs-02 get pods` twice, 20 seconds apart. When the status is `Running`, `kubectl logs` shows the new container, which has not failed yet. The interesting output belongs to the container that died before it.

### Hint

`kubectl logs <pod> --previous` prints the output of the previous instance of the container. Read its last line: it names exactly what the application is missing.

### Hint

Compare the variable name in the error with the `env` section of the Deployment (`kubectl get deploy billing -o yaml`). The value is wired to the right ConfigMap key but under a different variable name. `kubectl edit deployment billing` and rename it.

## Checks

- Variable DB_HOST of Deployment billing comes from key db_host of ConfigMap billing-config, which still holds db.internal
- The billing container logs that it connected to the database at db.internal
- Deployment billing has 1 ready replica whose container has not restarted

## Solution

```bash
k -n ts-logs-02 get pods                              # RESTARTS > 0, flips between Running, Error and CrashLoopBackOff
k -n ts-logs-02 logs deploy/billing                   # may show only the two start-up lines
k -n ts-logs-02 logs deploy/billing --previous        # FATAL: required environment variable DB_HOST is not set

k -n ts-logs-02 get configmap billing-config -o yaml  # keys db_host and db_port
k -n ts-logs-02 get deploy billing -o yaml | grep -A6 'env:'   # the value of db_host is injected as DB_HOSTNAME

k -n ts-logs-02 edit deployment billing               # change "name: DB_HOSTNAME" to "name: DB_HOST"
k -n ts-logs-02 rollout status deployment billing

sleep 30; k -n ts-logs-02 logs deploy/billing         # connected to database at db.internal
```

Without an editor, the rename can be done with a JSON patch (the variable is the first entry of the `env` list):

```bash
k -n ts-logs-02 patch deployment billing --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/env/0/name","value":"DB_HOST"}]'
```

Why it works: the kubelet keeps the log of the current container instance and of the one before it. While the restarted container is still in its quiet first 25 seconds, plain `kubectl logs` shows only its start-up lines; `--previous` shows the instance that crashed, including the fatal message. The message says the application wants `DB_HOST`, while the Deployment delivers the ConfigMap value under the name `DB_HOSTNAME`. Renaming the variable in the Pod template rolls out a new Pod that finds its setting, connects and stays up. Note that a reference to a ConfigMap key that does not exist looks different: the Pod stays in `CreateContainerConfigError` and never starts at all.
