---
id: dep-helm
title: Deploy existing packages with Helm
domain: deployment
competency: dep-helm
order: 3
minutes: 22
---

## The idea

An application on Kubernetes is rarely one object. It is a Deployment, a Service, a ConfigMap and more, and each environment wants slightly different settings. Helm packages all of that. Four words carry the whole topic:

- A **chart** is the package: manifest templates plus a `values.yaml` with default settings.
- **Values** are the settings. You override the defaults when you install.
- A **release** is one installed copy of a chart, with a name you choose. The same chart can be installed many times under different release names.
- A **revision** is one version of a release. Install creates revision 1; every upgrade or rollback adds one.

In the exam you do not write charts. You install, change, inspect, roll back and remove releases of existing charts. The lab has Helm v4; the commands also work in v3 except where noted.

## Find a chart and read its values

A chart can come from a repository, or be a local directory or `.tgz` file.

```bash
helm repo add traefik https://traefik.github.io/charts   # register a repository under a local name
helm repo update                                         # refresh the local copy of its index
helm search repo traefik                                 # charts in your repositories (--versions: all versions)

helm show values traefik/traefik | less                  # every setting and its default
helm show values ./shop                                  # the same for a chart directory
```

Run `helm show values` first in any Helm task: it gives the exact key names, such as `replicaCount` or `image.tag`.

## Install

The form is `helm install <release> <chart>`:

```bash
helm install web ./shop -n store --create-namespace \
  --set replicaCount=2 --set image.tag=1.28
```

| Flag | Meaning |
|---|---|
| `-n`, `--namespace` | Namespace of the release and its objects. Every later command needs it again. |
| `--create-namespace` | Create that namespace if it does not exist. |
| `--set a.b=value` | Override one value. Dots walk into nested keys. Repeat the flag for more values. |
| `-f file.yaml` | Override values from a file. Can be repeated; the last file wins. `--set` wins over `-f`. |
| `--version` | Chart version to take from a repository. Without it, the newest. |

A values file has the same shape as the chart's `values.yaml`, with only the keys you change:

```yaml
replicaCount: 2
image:
  tag: "1.28"        # keep the quotes: an unquoted 1.30 is the number 1.3
service:
  port: 8080
```

`helm template web ./shop -f my-values.yaml` prints the manifests Helm would send, without touching the cluster.

## Inspect a release

```bash
helm list -n store                  # releases in one namespace
helm list -A                        # releases in all namespaces
helm -n store status web            # status, revision, the chart's notes
helm -n store get values web        # the values you overrode (--all: defaults included)
helm -n store get manifest web      # the YAML that was applied
```

Helm keeps no server of its own. Each revision is saved as a Secret in the release's namespace, named like `sh.helm.release.v1.web.v1`:

```bash
kubectl -n store get secrets -l owner=helm
```

That is why a release seems to be missing when you forget `-n`, and why deleting the namespace deletes the release too.

## Upgrade, history and rollback

```bash
helm -n store upgrade web ./shop --reuse-values --set image.tag=1.28
helm -n store upgrade --install web ./shop --set replicaCount=2   # install if it does not exist yet
helm -n store history web                # 1 superseded, 2 deployed
helm -n store get values web --revision 1
helm -n store rollback web 1             # back to revision 1, saved as revision 3
helm -n store uninstall web              # removes the objects and the history
helm -n store upgrade web <repo>/<chart> --version <version>   # move a release to another chart version
```

More commands for work with a repository and a release:

| Command | What it does |
|---|---|
| `helm repo list`, `helm repo remove <name>` | Show or remove registered repositories |
| `helm show chart <chart>` | Name, version and app version of a chart |
| `helm pull <chart> --version <v> --untar` | Download a chart into the current directory and unpack it |
| `helm get manifest <release>`, `helm get all <release>` | What the release installed |
| `helm uninstall <release> --keep-history` | Remove the objects, keep the history. `helm list --uninstalled` shows it |

In `--set`, a comma separates several values (`--set a=1,b=2`), a list is written `--set 'hosts={a,b}'`, one list item `--set 'servers[0].port=80'`, and a comma inside a value needs a backslash (`--set 'note=x\,y'`). The single quotes keep the shell from touching the braces and brackets. `--set-string` keeps a value such as `"1.28"` a string.

`helm upgrade` needs the chart again, not only the release name. What happens to the values you set earlier depends on the flags:

| You run `helm upgrade` with | Values of the new revision |
|---|---|
| no `--set` and no `-f` | The same as the previous revision |
| `--set` or `-f` only | Chart defaults plus what you pass now. Earlier overrides are lost |
| `--reuse-values` and `--set` | The previous revision's values with the new ones on top |
| `--reset-values` | Chart defaults plus what you pass now |

A rollback restores the manifests and the values of the target revision. It never deletes history: it adds a revision. Without a revision number it goes back one step.

Helm does not wait for Pods. `helm install` and `helm upgrade` return as soon as the API server has accepted the objects, and the release shows `deployed` even when every new Pod is in `ImagePullBackOff`. Check with `kubectl rollout status`, or add `--wait`.

## What is different in Helm v4

| Topic | Helm v4 |
|---|---|
| `--atomic` | Renamed `--rollback-on-failure`. The old name still works with a warning |
| `helm list` | Shows releases in every status. There is no `-a` flag; filter with `--deployed`, `--failed`, `--pending` |
| New releases | Applied with server-side apply by default |

## Exam traps

- Forgetting `-n`. `helm list` shows nothing and the release looks gone; `helm list -A` finds it.
- Upgrading with one `--set` and silently resetting everything set at install time. Add `--reuse-values`, or repeat the old values.
- Trusting `STATUS: deployed`. It means Helm applied the manifests, not that the application runs.
- Changing or deleting a release's objects with `kubectl`. Helm does not know about it and the release record stays. Use `helm upgrade` and `helm uninstall`.
- An unquoted version in a values file (`tag: 1.30`) is read as a number. Quote it.

## Find it in the docs

- [Using Helm](https://helm.sh/docs/intro/using_helm/)
- [Cheat sheet](https://helm.sh/docs/intro/cheatsheet/)
- [helm install](https://helm.sh/docs/helm/helm_install/)
- [helm upgrade](https://helm.sh/docs/helm/helm_upgrade/)
- [helm rollback](https://helm.sh/docs/helm/helm_rollback/)

## Try it

`helm create` writes a starter chart to disk, so no repository is needed. Set the image tag yourself: the starter's default is not an image the lab uses.

```bash
kubectl create namespace try-helm
cd /tmp && helm create demo
helm show values ./demo | head -n 20

helm install web ./demo -n try-helm --set image.tag=1.27 --set replicaCount=2
helm list -n try-helm
helm -n try-helm get values web
kubectl -n try-helm get deploy,svc
kubectl -n try-helm get secrets -l owner=helm

helm -n try-helm upgrade web ./demo --reuse-values --set image.tag=1.28
helm -n try-helm history web
helm -n try-helm rollback web 1
helm -n try-helm get values web          # tag 1.27 again
helm -n try-helm uninstall web

kubectl delete namespace try-helm
rm -rf /tmp/demo
```

Then do the tasks for this topic.
