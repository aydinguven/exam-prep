# Writing content for CKAD Trainer

Everything the app shows is data in three places. Nothing has to be registered anywhere: files are picked up by name.

| Content | Location | Format |
|---|---|---|
| Lessons | `courses/ckad/lessons/<competency-id>.md` | Markdown with frontmatter |
| Tasks | `courses/ckad/lab/tasks/<task-id>/` | `task.md`, `setup.sh`, `check.sh`, `reset.sh` |
| Speed cards | `courses/ckad/cards/<any-name>.yaml` | YAML list (the domain comes from each card's competency) |
| Mock exams | `courses/ckad/exams/exam-<a|b>.yaml` plus tasks `ma-NN` / `mb-NN` | YAML |

Domain ids and competency ids are defined in `courses/ckad/course.json`. Use them exactly.

Working examples to copy: `courses/ckad/lab/tasks/dep-rolling-01/` (build task), `courses/ckad/lab/tasks/svc-services-01/` (troubleshooting task), `courses/ckad/lab/tasks/des-images-01/` (image task with files on `cp1`), `courses/ckad/cards/_example.yaml`.

## The reader

Knows `kubectl get pods`, `get nodes` and `logs`, and nothing else. Is a developer sitting the CKAD (Kubernetes v1.37) within a month. Explain each concept in plain words before using it, say why a command works, and prefer the fastest exam method (imperative commands and `--dry-run=client -o yaml`) over hand-written YAML.

CKAD is the application developer exam. It tests what you run on a cluster, not how the cluster is built: no kubeadm, no etcd, no node repair, no control plane troubleshooting. Never write a task that needs the user to touch a node's system services or `/etc/kubernetes`.

## The lab cluster

- Three Ubuntu 24.04 VMs built with kubeadm: `cp1` (control plane, has the usual `node-role.kubernetes.io/control-plane:NoSchedule` taint), `w1`, `w2` (workers). Hostnames resolve from every node. The user logs in on `cp1` as `ubuntu`, has passwordless `sudo`, a working `kubectl` (cluster-admin), and can `ssh w1` / `ssh w2`.
- The cluster may be shared with the CKA Trainer course, whose tasks use the id prefixes `f-`, `ts-`, `arch-`, `net-`, `work-`, `stor-`, `xa-`, `xb-`. Never create or touch anything with those prefixes, and never change cluster-wide settings (default StorageClass, add-on configuration, node labels or taints that you do not remove again in `reset.sh`).
- Pod network 10.244.0.0/16, Service network 10.96.0.0/12 (kubeadm default). NetworkPolicy is enforced (Calico).
- Add-ons present: see "Add-ons" at the bottom of this file. Do not rely on anything not listed there; if a task needs something else, its `setup.sh` installs it.
- The nodes have internet access. Use only small public images: `nginx:1.27`, `nginx:1.28`, `busybox:1.36`, `httpd:2.4`, `redis:7`, `registry.k8s.io/pause:3.10`.
- `kubectl` is aliased to `k` with completion for the user. In lesson and solution text, write the full `kubectl` in explanations and feel free to use `k` in solution command blocks.

## Lessons

Frontmatter: `id` (equals the competency id), `title`, `domain`, `competency`, `order` (position inside the domain, 1-based, following the order in `course.json`), `minutes` (reading time, 15-30).

Sections, in this order: `## The idea`, one or more how-to sections with commands and annotated YAML, `## Exam traps`, `## Find it in the docs` (links), `## Try it` (safe commands to run on the lab cluster, in a throwaway namespace the reader creates and deletes). 600-1500 words. Stay near 1100 where the topic allows, and go above it only to teach something a task on that curriculum line can ask for. The course is meant to be the only resource the learner needs: every object, command and field such a task needs is in a lesson, not only on a card or in a task solution. Tables for symptom/cause/fix. Every YAML block must be complete and valid for Kubernetes v1.37.

## Tasks

`task.md` frontmatter: `id` (equals the folder name), `title`, `domain`, `competency`, `host` (always `cp1` unless the task really has the user work on a worker), `minutes` (4-15), `difficulty` (1-3), `kind` (`build` or `troubleshoot`), `snapshot` (always `false`: no CKAD task may damage a node), `docs` (list of `label` + `url`).

Body sections, exactly these headings:

- `## Task`: exam-style wording. State exact names, namespaces, images, paths and values so the result can be checked. Do not give away the method.
- `## Hints`: 2-4 `### Hint` subsections, from gentle to nearly the answer.
- `## Checks`: a bullet list, one bullet per `check` line in `check.sh`, same order, same wording.
- `## Solution`: commands in fenced blocks, then a short "Why it works" paragraph.

Scripts (bash, LF line endings, start with `#!/usr/bin/env bash` then `source "$LAB_DIR/lib.sh"`):

- They run on `cp1` as root through `sudo ckad setup|check|reset <id>`, with `KUBECONFIG=/etc/kubernetes/admin.conf`.
- Helpers from `lab/lib.sh` (shared by every course): `fresh_ns <ns>`, `on_node <node> "<command>"` (runs as root on that node), `as_user "<command>"` (runs as the lab user from their home directory), `wait_for <seconds> <command...>`, `check "<description>" <command...>` (passes if the command exits 0). `$LAB_USER` is the lab user's name.
- `setup.sh` runs with `bash -e` and must be safe to run twice. Namespaced work goes in a namespace named exactly like the task id (`fresh_ns <id>`). Cluster-scoped objects (PV, StorageClass, ClusterRole, ClusterRoleBinding, IngressClass, CRD, PriorityClass) get the task id as a name prefix so tasks never collide. A CRD's group must be unique to the task as well: use the task id without dashes, for example `widgets.envcrd01.example.com` for task `env-crd-01`. Wait for what you create to be ready before returning.
- `check.sh` contains only `check` lines (plus variables). Each `check` line starts at column 0 with the word `check`. Verify the outcome the task asked for, not the method. Use `wait_for` inside a check when the state needs a moment to settle. Never leave anything behind (delete probe Pods).
- `reset.sh` removes everything the task created and repairs anything setup changed, including files on `cp1`.
- Troubleshooting setups break exactly one thing (occasionally two for difficulty 3), in a way that has a single clear fix inside the application's own objects (a wrong selector, port, image tag, probe, command, key name, quota, policy, securityContext and so on).

Doc links may only point to sites allowed in the CKAD exam: `kubernetes.io/docs`, `kubernetes.io/blog`, `helm.sh/docs`. The Gateway API site is allowed in the CKA exam only: do not link it.

### Files on cp1

Some tasks have the user read or write files (a Dockerfile, a manifest to repair, a Helm chart, a Kustomize tree, an answer file).

- Everything lives under `/opt/ckad/<task-id>/`. `setup.sh` creates it for the lab user and starts clean:

  ```bash
  DIR=/opt/ckad/<task-id>
  rm -rf "$DIR"
  install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
  ```

  Files that setup writes there must be owned by the lab user too (`chown -R "$LAB_USER": "$DIR"` after writing).
- `reset.sh` removes the directory.
- Answer files: say exactly what the file must contain (for example "only the Pod name, on one line"). In the check, strip whitespace before comparing.
- Helm charts and Kustomize trees are generated by `setup.sh` under that directory. Do not depend on chart repositories on the internet.
- Helm releases are stored in the cluster, so a check running as root sees a release the user installed: `helm -n <ns> status <release>`.

### Container images

The user builds images on `cp1` with `podman` (rootless, as `ubuntu`). `docker` is not installed; the commands are the same, and lessons should say so because the exam offers both.

- The images a user builds are in that user's own store. Checks must look there with `as_user`: `check "..." as_user "podman image exists localhost/shop:1.0"`. Never call `podman` directly as root in a check.
- A locally built image `shop:1.0` is stored as `localhost/shop:1.0`. Ask for names without a registry in the task text and check `localhost/<name>:<tag>`.
- In every Dockerfile that setup writes, the base image is fully qualified: `FROM docker.io/library/busybox:1.36`. (The add-on installer also sets `docker.io` as the search registry, so a short `FROM busybox:1.36` the user types works too.)
- The cluster nodes cannot pull images built on `cp1` (there is no registry in the lab). Image tasks therefore end at: build, tag, inspect, run a container locally with `podman run`, or save to an archive file (`podman save -o file.tar <image>` writes docker-archive format, `--format oci-archive` writes OCI). Never ask the user to run a locally built image in a Pod.
- To check an archive without loading it: a docker-archive contains `manifest.json` with `RepoTags`; an OCI archive contains `index.json` and `oci-layout`. Example: `check "..." bash -c "tar -xOf $DIR/shop.tar manifest.json | jq -e '.[0].RepoTags | index(\"localhost/shop:1.0\")'"`.
- `reset.sh` removes the images the task asked for: `as_user "podman rmi -f localhost/shop:1.0" >/dev/null 2>&1 || true`.

## Speed cards

A YAML list. Each card: `id` (`<competency>-cNN`), `competency`, `front` (what to produce from memory, one sentence), `back` (markdown, normally one fenced command or a minimal YAML). A card tests one thing that should take under 30 seconds.

## Mock exam tasks

Same format as tasks, ids `ma-01` to `ma-17` and `mb-01` to `mb-17`, namespace equal to the id. All 17 setups of one exam run at the same time on the same cluster (four at once) and all are then solved in one sitting, so they must not interfere with each other: every task stays inside its own namespace, its own `/opt/ckad/<id>/` directory and its own prefixed cluster-scoped names. The points in `courses/ckad/exams/exam-<a|b>.yaml` sum to 100 and, per domain, equal the exam weights (design 20, deployment 20, observability 15, environment 25, networking 20).

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler.

## Add-ons

Versions checked against the projects' own release pages on 2026-12-07.

| Add-on | Version | What tasks can rely on |
|---|---|---|
| Kubernetes | v1.37 on a lab built for this app; v1.36 or v1.37 on a cluster shared with CKA Trainer | Write everything so it is valid on both |
| containerd | 2.2.x (Ubuntu package) | The container runtime on the nodes. Users do not touch it |
| Calico | v3.33.1, operator install | Pod CIDR 10.244.0.0/16, NetworkPolicy enforced |
| metrics-server | v0.9.1 | `kubectl top`, HPA metrics. Deployment `metrics-server` in `kube-system` |
| local-path-provisioner | v0.0.38 | StorageClass `local-path` (provisioner `rancher.io/local-path`, `WaitForFirstConsumer`, reclaim `Delete`). It is NOT marked default, so a PVC must name it in `storageClassName` |
| Helm | v4 | `helm` on `cp1` |
| Traefik | chart 43.1.0 (Traefik v3.8), namespace `traefik`, Service type NodePort | IngressClass `traefik` (default class) |
| podman, jq | Ubuntu packages | On `cp1` only. `podman` rootless for the lab user |

Facts that differ from older study material, all confirmed in the v1.37 docs:

- ingress-nginx is retired and archived. Never use it or its annotations (no `nginx.ingress.kubernetes.io/rewrite-target`). Ingress examples use `ingressClassName: traefik` here. Ingress tasks check the spec of the Ingress object (host, path, pathType, backend Service name and port, class), not live traffic.
- The Endpoints API is deprecated since v1.33; teach and check EndpointSlice (`kubectl get endpointslices`), and mention `kubectl get endpoints` only as the legacy view.
- HPA is `autoscaling/v2`. In-place Pod resize is stable (v1.35). Native sidecar containers (init containers with `restartPolicy: Always`) are stable (v1.33) and are the documented way to write a sidecar. `kubectl debug` with ephemeral containers is stable.
- CronJob and Job are `batch/v1`. PodDisruptionBudget is `policy/v1`. Ingress is `networking.k8s.io/v1`. Old versions such as `batch/v1beta1`, `policy/v1beta1`, `extensions/v1beta1` and `autoscaling/v2beta2` are no longer served, which is what API deprecation tasks are about. `kubectl convert` is a separate plugin and is not installed: tasks fix manifests by hand with `kubectl explain` and `kubectl api-resources`.
- A ServiceAccount no longer gets a long-lived token Secret. Pods get a projected, time-limited token; `kubectl create token <sa>` issues one on request.
- Pod Security Admission is built in: namespaces opt in with labels such as `pod-security.kubernetes.io/enforce=restricted`. PodSecurityPolicy no longer exists.
- ValidatingAdmissionPolicy is stable (v1.30).

If you are not certain a field, flag or API version is right for v1.37, look it up on kubernetes.io before writing it.
