---
id: arch-rbac-02
title: Cluster-wide read access with a ClusterRole
domain: architecture
competency: arch-rbac
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
---

## Task

Namespace `arch-rbac-02` contains a ServiceAccount named `monitor`, used by a monitoring agent.

1. Create a ClusterRole named `arch-rbac-02-node-viewer` that allows `get`, `list` and `watch` on `nodes` and `persistentvolumes`.
2. Create a ClusterRoleBinding named `arch-rbac-02-node-viewer-binding` that grants this ClusterRole to the ServiceAccount `monitor`.
3. The agent must also be able to read the usual workload objects (Pods, Deployments, Services and so on), but **only inside namespace `arch-rbac-02`**. Use the built-in ClusterRole `view` for this, granted through a RoleBinding named `monitor-view`.

The ServiceAccount must not be able to change anything, and must not be able to read Pods in other namespaces.

## Hints

### Hint

Nodes and PersistentVolumes are not in any namespace. Only a ClusterRole can name them, and only a ClusterRoleBinding can grant them.

### Hint

`kubectl create clusterrole NAME --verb=... --resource=nodes,persistentvolumes` and `kubectl create clusterrolebinding NAME --clusterrole=... --serviceaccount=<ns>:<name>`.

### Hint

A RoleBinding may point at a ClusterRole. The rules then apply only in the RoleBinding's namespace: `kubectl -n arch-rbac-02 create rolebinding monitor-view --clusterrole=view --serviceaccount=arch-rbac-02:monitor`.

## Checks

- monitor can get, list and watch Nodes and PersistentVolumes
- ClusterRoleBinding arch-rbac-02-node-viewer-binding refers to ClusterRole arch-rbac-02-node-viewer
- RoleBinding monitor-view in arch-rbac-02 refers to ClusterRole view
- monitor can list Pods and Deployments in namespace arch-rbac-02
- monitor cannot list Pods in namespace default or kube-system
- monitor cannot delete Nodes, create Pods or read Secrets

## Solution

```bash
k create clusterrole arch-rbac-02-node-viewer \
  --verb=get,list,watch --resource=nodes,persistentvolumes

k create clusterrolebinding arch-rbac-02-node-viewer-binding \
  --clusterrole=arch-rbac-02-node-viewer --serviceaccount=arch-rbac-02:monitor

k -n arch-rbac-02 create rolebinding monitor-view \
  --clusterrole=view --serviceaccount=arch-rbac-02:monitor

SA=system:serviceaccount:arch-rbac-02:monitor
k auth can-i list nodes --as=$SA                      # yes
k auth can-i list pods -n arch-rbac-02 --as=$SA       # yes
k auth can-i list pods -n default --as=$SA            # no
```

Why it works: a ClusterRole is the same kind of rule list as a Role, but it is not tied to a namespace, so it can name cluster-scoped resources such as nodes. How far it reaches depends on the binding. A ClusterRoleBinding grants it everywhere. A RoleBinding that refers to a ClusterRole grants the same rules only in the RoleBinding's own namespace, which is how one ClusterRole such as `view` is reused in many namespaces. `view` is read-only and leaves out Secrets on purpose.
