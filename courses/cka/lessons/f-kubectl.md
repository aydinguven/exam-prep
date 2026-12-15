---
id: f-kubectl
title: kubectl fluency
domain: foundations
competency: f-kubectl
order: 2
minutes: 30
---

## The idea

The exam is two hours for 15 to 20 tasks, about six minutes each. People who know Kubernetes still fail because they type YAML by hand. The skill to build is a fixed workflow:

1. **Create with a command** when one exists (`kubectl run`, `kubectl create ...`, `kubectl expose`).
2. When the command cannot set everything, let it **write the YAML for you** with `--dry-run=client -o yaml > file.yaml`, edit the few missing lines, then `kubectl apply -f file.yaml`.
3. **Look things up in the terminal** with `kubectl explain` and `--help` before opening the browser.

Every kubectl command has the same shape: `kubectl <verb> <resource type> <name> <flags>`. Learn the verbs and the rest follows.

## Set up the shell first

The lab and the exam already give you this, but know how to restore it:

```bash
alias k=kubectl
source <(kubectl completion bash)
complete -o default -F __start_kubectl k
export do='--dry-run=client -o yaml'      # then: k run web --image=nginx:1.27 $do
```

With completion, press Tab after a few letters of a resource type, a name or a flag.

## Contexts and namespaces

A **namespace** is a folder for objects inside one cluster. A **context** is a saved "which cluster, which user, which default namespace" entry in your kubeconfig. Every exam task starts by telling you which context or host to use. Being in the wrong place scores zero.

```bash
kubectl config get-contexts                     # the * marks the current one
kubectl config use-context <name>               # switch cluster
kubectl config set-context --current --namespace=shop   # make shop the default namespace
kubectl config view --minify | grep namespace   # which namespace am I in?
```

`-n shop` on a command overrides the default for that command only. `-A` means all namespaces. If a task works in one namespace for several steps, set it as default, and set it back to `default` afterwards.

## Create things imperatively

| You need | Command |
|---|---|
| Pod | `kubectl run web --image=nginx:1.27 --labels=app=web,tier=front --env=MODE=demo --port=80` |
| Pod with its own command | `kubectl run box --image=busybox:1.36 --command -- sleep 3600` |
| Throwaway test Pod | `kubectl run tmp --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- http://web` |
| Deployment | `kubectl create deployment web --image=nginx:1.27 --replicas=3 --port=80` |
| Service for a Deployment | `kubectl expose deployment web --port=80 --target-port=8080 --name=web-svc --type=NodePort` |
| Namespace | `kubectl create namespace shop` |
| ConfigMap | `kubectl create configmap app-cfg --from-literal=COLOR=blue --from-file=app.conf` |
| Secret | `kubectl create secret generic db --from-literal=password=s3cret` |
| Job | `kubectl create job once --image=busybox:1.36 -- sh -c 'echo done'` |
| CronJob | `kubectl create cronjob tick --image=busybox:1.36 --schedule='*/5 * * * *' -- date` |
| ServiceAccount | `kubectl create serviceaccount app-sa` |
| Role | `kubectl create role reader --verb=get,list,watch --resource=pods` |
| RoleBinding | `kubectl create rolebinding read-pods --role=reader --serviceaccount=shop:app-sa` |

In `kubectl run`, everything after ` -- ` becomes the container's arguments; with `--command` it replaces the image's start command instead.

Changing what already exists:

```bash
kubectl scale deployment web --replicas=5
kubectl set image deployment/web nginx=nginx:1.28      # <container name>=<new image>
kubectl label pod web tier=front                       # add a label
kubectl label pod web tier=back --overwrite            # change it
kubectl label pod web tier-                            # remove it (trailing minus)
kubectl annotate deployment web owner=team-a
kubectl taint nodes w1 dedicated=db:NoSchedule         # key=value:effect
kubectl taint nodes w1 dedicated=db:NoSchedule-        # remove it
```

## Generate YAML, edit, apply

`--dry-run=client` means "build the object but do not send it". `-o yaml` prints it. Together they turn any create command into a manifest generator:

```bash
kubectl create deployment web --image=nginx:1.27 --replicas=2 --dry-run=client -o yaml > web.yaml
vim web.yaml                    # add what the flags could not: probes, volumes, resources ...
kubectl apply -f web.yaml
```

The same trick gives you a Service manifest (`kubectl expose ... --dry-run=client -o yaml`) or a Pod to turn into something else. Keep the files: if a task goes wrong you fix the file and apply again.

For an object that already exists:

```bash
kubectl edit deployment web                      # opens the live object in vim; saving applies it
kubectl get pod web -o yaml > pod.yaml           # export, edit, then:
kubectl replace --force -f pod.yaml              # delete and recreate in one step
```

Most fields of a running Pod cannot be changed. `kubectl edit pod` will refuse and save your attempt to a file under `/tmp`; run `kubectl replace --force -f` on that file. Deployments do not have this problem: edit the Deployment and it replaces its Pods for you.

Deleting waits 30 seconds for a graceful stop by default. Save the time:

```bash
kubectl delete pod web --now                       # 1 second grace period
kubectl delete pod web --force --grace-period=0    # do not wait at all
```

## The documentation inside kubectl

```bash
kubectl explain pod.spec.containers             # fields at this level, with types
kubectl explain pod.spec --recursive | less     # the whole field tree, names only
kubectl explain deployment.spec.strategy
kubectl create cronjob --help                   # flags and ready-made examples
kubectl api-resources                           # every type: short name, API group, namespaced or not, kind
kubectl api-resources --namespaced=false        # cluster-wide types only
```

`explain` answers "what is this field called and where does it go". `--help` answers "what is the flag". `api-resources` answers "what is the `apiVersion` and short name" (`po`, `deploy`, `svc`, `cm`, `ns`, `no`, `pvc`, `sa`, `netpol`).

## Reading the cluster

```bash
kubectl get pods -o wide                        # adds IP and node
kubectl get pods -A                             # all namespaces
kubectl get pods --show-labels
kubectl get pods -l app=web,tier!=back          # label selector
kubectl get pod web -o yaml                     # the full object, spec and status
kubectl describe pod web                        # human summary, Events at the bottom
kubectl get all                                 # the common workload types in one list
```

When a task says "write the ... to a file", you need exact fields, not a table:

```bash
# jsonpath: print one field. The path is what you see in -o yaml.
kubectl get pod web -o jsonpath='{.spec.nodeName}'
kubectl get pods -o jsonpath='{.items[*].metadata.name}'

# One line per item
kubectl get pods -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.podIP}{"\n"}{end}'

# Filter inside a list
kubectl get node w1 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}'

# custom-columns: your own table. HEADER:path, comma separated.
kubectl get pods -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
kubectl get pods -o custom-columns=NAME:.metadata.name --no-headers

# Sorting
kubectl get pods --sort-by=.metadata.creationTimestamp      # oldest first
kubectl get pv --sort-by=.spec.capacity.storage
```

Four more commands that save time:

```bash
kubectl get pods --field-selector status.phase=Running          # filter on a field instead of a label
kubectl wait --for=condition=Ready pod/web --timeout=60s        # block until true (default timeout 30s)
kubectl port-forward svc/web 8080:80                            # local port 8080 to the Service, until Ctrl+C
kubectl cp web:/etc/nginx/nginx.conf ./nginx.conf               # copy out of a Pod (needs tar in the image)
```

A `get` of several objects returns a list, so its paths start with `.items[*]`. A `get` of one named object starts directly at `.metadata`. In `--sort-by` and `custom-columns` you write the path of a single item, without `.items`.

## Exam traps

- Working in the wrong namespace or context. Read the first line of every task.
- Typing `--dry-run` without `=client`, or forgetting `-o yaml`, and creating the object by accident.
- Leaving junk in generated YAML is fine (`status: {}`, `resources: {}`). Do not waste time removing it.
- `kubectl create` fails if the object exists. `kubectl apply` creates or updates. Use `apply` for files you may run twice.
- `kubectl expose` copies the selector from the Deployment. `kubectl create service clusterip web` instead assumes the label `app=web`. Prefer `expose`.
- Unquoted jsonpath. Always put the expression in single quotes, or the shell eats the braces and brackets.
- Spending minutes in the browser for a flag that `--help` shows in two seconds.

## Find it in the docs

- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [kubectl command reference](https://kubernetes.io/docs/reference/kubectl/)
- [JSONPath support](https://kubernetes.io/docs/reference/kubectl/jsonpath/)
- [Imperative commands](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/imperative-command/)

## Try it

```bash
kubectl create namespace kc-demo
kubectl config set-context --current --namespace=kc-demo

kubectl run web --image=nginx:1.27 --labels=app=web --env=MODE=demo
kubectl create deployment api --image=httpd:2.4 --replicas=2 --dry-run=client -o yaml > /tmp/api.yaml
cat /tmp/api.yaml
kubectl apply -f /tmp/api.yaml

kubectl get pods -o wide --show-labels
kubectl get pods -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName,IMAGE:.spec.containers[0].image
kubectl get pods --sort-by=.metadata.creationTimestamp
kubectl get pod web -o jsonpath='{.spec.containers[0].env[0].value}{"\n"}'
kubectl explain pod.spec.containers.env

kubectl config set-context --current --namespace=default
kubectl delete namespace kc-demo
```

Then do the three kubectl tasks.
