---
id: base-objects-02
title: A one-shot Pod with its own command and arguments
domain: foundations
competency: base-objects
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Define a command and arguments for a container
    url: https://kubernetes.io/docs/tasks/inject-data-application/define-command-argument-container/
  - label: Pod lifecycle
    url: https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/
  - label: kubectl run
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_run/
---

## Task

In namespace `base-objects-02`, create a Pod named `report` with a single container that prints one line and then stops for good.

- image `busybox:1.36`
- the `command` of the container is exactly one item: `echo`
- the `args` of the container are exactly three items, in this order: `batch`, `42`, `done`
- the Pod's `restartPolicy` is `Never`

When the container has run, the Pod must show the status `Completed` (phase `Succeeded`) and `kubectl logs` for the Pod must print exactly:

```text
batch 42 done
```

## Hints

### Hint

`command` and `args` are two separate lists in the container spec. `kubectl run ... --command -- echo batch 42 done` puts all four words in `command`; without `--command` all four go to `args`. Neither is what the task asks, so generate a manifest with `--dry-run=client -o yaml` and edit it.

### Hint

`kubectl run` has the flag `--restart=Never`, which sets `restartPolicy` in the generated manifest. With the default `Always`, the kubelet would start the container again each time `echo` exits and the Pod would end up in `CrashLoopBackOff`.

### Hint

In the file, write `command: ["echo"]` and `args: ["batch", "42", "done"]`. The quotes around `42` matter: every item of `args` must be a string, and YAML reads a bare `42` as a number. A Pod's command cannot be changed once it exists: if you got it wrong, delete the Pod and apply the file again.

## Checks

- Pod report has a single container with image busybox:1.36
- The command of the container is the single word echo
- The args of the container are the three items batch, 42 and done
- The restartPolicy of Pod report is Never
- Pod report has finished with phase Succeeded
- The log of Pod report is exactly the line batch 42 done

## Solution

```bash
k -n base-objects-02 run report --image=busybox:1.36 --restart=Never \
  --dry-run=client -o yaml --command -- echo batch 42 done > report.yaml

vim report.yaml      # split the generated command list into command and args
```

The file after the edit:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: report
  labels:
    run: report
spec:
  restartPolicy: Never
  containers:
  - name: report
    image: busybox:1.36
    command: ["echo"]
    args: ["batch", "42", "done"]
```

```bash
k -n base-objects-02 apply -f report.yaml
k -n base-objects-02 get pod report        # STATUS Completed
k -n base-objects-02 logs report           # batch 42 done
```

Why it works: `command` replaces the image's ENTRYPOINT and `args` replaces its CMD. The container runs the command followed by the args, here `echo batch 42 done`, and whatever a container writes to standard output is its log. `echo` exits with code 0 straight away. With `restartPolicy: Never` the kubelet leaves the container stopped, the Pod's phase becomes `Succeeded` and `kubectl get` shows `Completed`. The log of a finished Pod stays readable until the Pod is deleted. `kubectl run` can fill only one of the two lists, which is why this task is "generate, edit, apply" and not a single command.
