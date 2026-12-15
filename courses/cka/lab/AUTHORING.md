# Writing content for CKA Trainer

Everything the app shows is data in three places. Nothing has to be registered anywhere: files are picked up by name.

| Content | Location | Format |
|---|---|---|
| Lessons | `courses/cka/lessons/<competency-id>.md` | Markdown with frontmatter |
| Tasks | `courses/cka/lab/tasks/<task-id>/` | `task.md`, `setup.sh`, `check.sh`, `reset.sh` |
| Speed cards | `courses/cka/cards/<domain-id>.yaml` | YAML list (the domain comes from each card's competency) |
| Mock exams | `courses/cka/exams/exam-<a|b>.yaml` plus tasks `xa-NN` / `xb-NN` | YAML |

Domain ids and competency ids are defined in `courses/cka/course.json`. Use them exactly.

Working examples to copy: `courses/cka/lessons/ts-nodes.md`, `courses/cka/lab/tasks/ts-nodes-01/`, `courses/cka/lab/tasks/work-deploy-01/`, `courses/cka/cards/_example.yaml`.

## The reader

Knows `kubectl get pods`, `get nodes` and `logs`, and nothing else. Is sitting the CKA (Kubernetes v1.37) within a month. Explain each concept in plain words before using it, say why a command works, and prefer the fastest exam method (imperative commands and `--dry-run=client -o yaml`) over hand-written YAML.

## The lab cluster

- Three Ubuntu 24.04 VMs built with kubeadm: `cp1` (control plane, has the usual `node-role.kubernetes.io/control-plane:NoSchedule` taint), `w1`, `w2` (workers). Hostnames resolve from every node. The user logs in as `ubuntu`, has passwordless `sudo`, and can `ssh w1` / `ssh w2` from `cp1`.
- containerd runtime, `crictl` installed. Control plane components are static Pods in `/etc/kubernetes/manifests`. etcd is a local static Pod; certificates under `/etc/kubernetes/pki/etcd/`.
- The cluster may be shared with the CKAD Trainer app, whose tasks use the id prefixes `base-`, `des-`, `dep-`, `obs-`, `env-`, `svc-`, `ma-`, `mb-` and the paths `/opt/ckad` and `~/ckad-lab`. Never create or touch anything with those names.
- Pod network 10.244.0.0/16, Service network 10.96.0.0/12 (kubeadm default). NetworkPolicy is enforced.
- Add-ons present: see "Add-ons" at the bottom of this file. Do not rely on anything not listed there; if a task needs something else, its `setup.sh` installs it.
- The nodes have internet access. Use only small public images: `nginx:1.27`, `nginx:1.28`, `busybox:1.36`, `httpd:2.4`, `redis:7`, `registry.k8s.io/pause:3.10`.
- `kubectl` is aliased to `k` with completion for the user. In lesson and solution text, write the full `kubectl` in explanations and feel free to use `k` in solution command blocks.

## Lessons

Frontmatter: `id` (equals the competency id), `title`, `domain`, `competency`, `order` (position inside the domain, 1-based), `minutes` (reading time, 15-30).

Sections, in this order: `## The idea`, one or more how-to sections with commands and annotated YAML, `## Exam traps`, `## Find it in the docs` (links), `## Try it` (safe commands to run on the lab cluster). 600-1500 words. Stay near 1100 where the topic allows, and go above it only to teach something a task on that curriculum line can ask for. The course is meant to be the only resource the learner needs: every object, command and field such a task needs is in a lesson, not only on a card or in a task solution. Tables for symptom/cause/fix. Every YAML block must be complete and valid for Kubernetes v1.37.

## Tasks

`task.md` frontmatter: `id` (equals the folder name), `title`, `domain`, `competency`, `host` (`cp1`, `w1` or `w2`: where the user is told to work), `minutes` (4-15), `difficulty` (1-3), `kind` (`build` or `troubleshoot`), `snapshot` (`true` only if setup damages a node or control plane component in a way that could leave the cluster unusable if the user gets lost), `docs` (list of `label` + `url`).

Body sections, exactly these headings:

- `## Task`: exam-style wording. State exact names, namespaces, images, paths and values so the result can be checked. Do not give away the method.
- `## Hints`: 2-4 `### Hint` subsections, from gentle to nearly the answer.
- `## Checks`: a bullet list, one bullet per `check` line in `check.sh`, same order, same wording.
- `## Solution`: commands in fenced blocks, then a short "Why it works" paragraph.

Scripts (bash, LF line endings, start with `#!/usr/bin/env bash` then `source "$LAB_DIR/lib.sh"`):

- They run on `cp1` as root through `sudo cka setup|check|reset <id>`, with `KUBECONFIG=/etc/kubernetes/admin.conf`.
- Helpers from `lab/lib.sh` (shared by every course): `fresh_ns <ns>`, `on_node <node> "<command>"` (runs as root on that node), `wait_for <seconds> <command...>`, `check "<description>" <command...>` (passes if the command exits 0).
- `setup.sh` runs with `bash -e` and must be safe to run twice. Namespaced work goes in a namespace named exactly like the task id (`fresh_ns <id>`). Cluster-scoped objects (PV, StorageClass, ClusterRole, ClusterRoleBinding, IngressClass, CRD, PriorityClass) get the task id as a name prefix so tasks never collide. A CRD's group must be unique to the task as well: use the task id as its first label, for example group `arch-crd-01.example.com` (CRD `backups.arch-crd-01.example.com`). Wait for what you create to be ready before returning.
- `check.sh` contains only `check` lines (plus variables). Each `check` line starts at column 0 with the word `check`, and its description matches the bullet in `task.md` word for word (`npm run review` compares them). Verify the outcome the task asked for, not the method. Use `wait_for` inside a check when the state needs a moment to settle. Never leave anything behind (delete probe Pods).
- `reset.sh` removes everything the task created and repairs anything setup broke, including on other nodes.
- Troubleshooting setups break exactly one thing (occasionally two for difficulty 3), in a way that has a single clear fix. Keep a backup of any file you alter at `/root/cka-backup/<task-id>/` on the node concerned so `reset.sh` can restore it.

Doc links may only point to sites allowed in the exam: `kubernetes.io/docs`, `kubernetes.io/blog`, `helm.sh/docs`, `gateway-api.sigs.k8s.io`.

## Speed cards

One YAML list per domain file. Each card: `id` (`<competency>-cNN`), `competency`, `front` (what to produce from memory, one sentence), `back` (markdown, normally one fenced command or a minimal YAML). A card tests one thing that should take under 30 seconds.

## Mock exam tasks

Same format as tasks, ids `xa-01` to `xa-17` and `xb-01` to `xb-17`, namespace equal to the id. All 17 setups of one exam run on the same cluster, four at once (`TRAINER_JOBS`; setups that drain a node run first, alone), and all are then solved in one sitting, so they must not interfere with each other: every task stays inside its own namespace and its own prefixed cluster-scoped names, no control-plane breakage, at most one task that damages a worker (use `w2`, and no other task in that exam may depend on `w2`).

## Style

Plain, direct English. Sentence-case headings. No em dashes. No filler.

## Add-ons

Versions checked against the projects' own release pages on 2026-12-07.

| Add-on | Version | What tasks can rely on |
|---|---|---|
| Kubernetes | v1.36.7 at first, v1.37.3 after the upgrade lab | Write everything so it is valid on both |
| containerd | 2.2.x (Ubuntu package) | Config at `/etc/containerd/config.toml`, socket `/run/containerd/containerd.sock` |
| Calico | v3.33.1, operator install | Pod CIDR 10.244.0.0/16, NetworkPolicy enforced, namespaces `tigera-operator` and `calico-system` |
| metrics-server | v0.9.1 | `kubectl top`, HPA metrics. Deployment `metrics-server` in `kube-system` |
| local-path-provisioner | v0.0.38 | StorageClass `local-path` (provisioner `rancher.io/local-path`, `WaitForFirstConsumer`, reclaim `Delete`). It is NOT marked default |
| Helm | v4 | `helm` on `cp1` |
| Gateway API CRDs | v1.7.0 standard channel | `gateway.networking.k8s.io/v1` for GatewayClass, Gateway, HTTPRoute |
| Traefik | chart 43.1.0 (Traefik v3.8), namespace `traefik`, Service type NodePort | IngressClass `traefik` (default class), GatewayClass `traefik` |
| etcdctl, etcdutl | v3.6.x in `/usr/local/bin` on `cp1` | Snapshot with `etcdctl snapshot save`, restore with `etcdutl snapshot restore` |

Facts that differ from older study material, all confirmed in the v1.37 docs:

- ingress-nginx is retired and archived. Never use it or its annotations. Ingress examples use `ingressClassName: traefik` here; the Ingress API is frozen and the docs recommend Gateway API.
- The Endpoints API is deprecated since v1.33; teach and check EndpointSlice (`kubectl get endpointslices`), and mention `kubectl get endpoints` only as the legacy view.
- HPA is `autoscaling/v2`. In-place Pod resize is stable (v1.35). Native sidecar containers (init containers with `restartPolicy: Always`) are stable (v1.33). `kubectl debug node/<node> -it --image=busybox:1.36` is documented.
- kubeadm prerequisites in the docs are now only swap off and `net.ipv4.ip_forward = 1`. containerd 2.x uses `[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runc.options] SystemdCgroup = true`.
- Worker upgrade order: upgrade kubeadm (and kubectl), `kubeadm upgrade node`, then drain, upgrade kubelet, restart, uncordon. Package repo is `https://pkgs.k8s.io/core:/stable:/v1.37/deb/` in `/etc/apt/sources.list.d/kubernetes.list`.
- etcd restore is `etcdutl --data-dir <dir> snapshot restore <file>`; `etcdctl snapshot restore` is deprecated. etcd certificates: `/etc/kubernetes/pki/etcd/ca.crt`, `server.crt`, `server.key`.
- Traefik only programs Gateway listeners on its own entry point ports, so a user-made Gateway on port 80 may not show `Programmed`. Gateway and HTTPRoute tasks therefore check the spec of the objects, not live traffic or status. Ingress tasks likewise check the spec.

If you are not certain a field, flag or API version is right for v1.37, look it up on kubernetes.io before writing it.
