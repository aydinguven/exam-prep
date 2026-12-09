---
id: xb-02
title: Cluster-wide read access for a ServiceAccount
domain: architecture
competency: arch-rbac
host: cp1
minutes: 5
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
  - label: kubectl auth can-i
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_auth/kubectl_auth_can-i/
---

## Task

ServiceAccount `auditor` exists in namespace `xb-02`. Give it these permissions and nothing more:

1. Create a ClusterRole `xb-02-node-reader` that allows `get`, `list` and `watch` on `nodes` and `persistentvolumes`.
2. Create a ClusterRoleBinding `xb-02-node-reader` that grants this ClusterRole to the ServiceAccount in the whole cluster.
3. In namespace `xb-02` only, the ServiceAccount must also be able to `create` and `delete` `deployments`. Use a Role `deploy-manager` and a RoleBinding `deploy-manager`.
4. Ask the cluster whether the ServiceAccount may delete nodes, and write the one-word answer (`yes` or `no`) to `/opt/cka/xb-02/can-delete-nodes.txt`.

## Hints

### Hint

`kubectl create clusterrole`, `create clusterrolebinding`, `create role` and `create rolebinding` build all four objects without YAML. `--verb` and `--resource` take comma-separated lists.

### Hint

A ServiceAccount subject is written `--serviceaccount=<namespace>:<name>`. Nodes and PersistentVolumes are cluster-scoped, so only a ClusterRoleBinding can grant them. Deployments limited to one namespace need a Role and a RoleBinding in that namespace.

### Hint

Test as the ServiceAccount: `kubectl auth can-i list nodes --as=system:serviceaccount:xb-02:auditor`. Redirect the output of the delete question into the file.

## Checks

- ServiceAccount auditor can list nodes and watch persistentvolumes in the whole cluster
- ClusterRole xb-02-node-reader grants only get, list and watch
- ClusterRoleBinding xb-02-node-reader binds that ClusterRole to the ServiceAccount
- The ServiceAccount can create and delete deployments in namespace xb-02
- The ServiceAccount can create deployments in xb-02 but not in namespace default
- File can-delete-nodes.txt holds the answer no

## Solution

```bash
k create clusterrole xb-02-node-reader --verb=get,list,watch --resource=nodes,persistentvolumes
k create clusterrolebinding xb-02-node-reader --clusterrole=xb-02-node-reader --serviceaccount=xb-02:auditor

k -n xb-02 create role deploy-manager --verb=create,delete --resource=deployments
k -n xb-02 create rolebinding deploy-manager --role=deploy-manager --serviceaccount=xb-02:auditor

k auth can-i list nodes --as=system:serviceaccount:xb-02:auditor                        # yes
k auth can-i create deployments -n xb-02 --as=system:serviceaccount:xb-02:auditor       # yes
k auth can-i create deployments -n default --as=system:serviceaccount:xb-02:auditor     # no
k auth can-i delete nodes --as=system:serviceaccount:xb-02:auditor > /opt/cka/xb-02/can-delete-nodes.txt
cat /opt/cka/xb-02/can-delete-nodes.txt                                                  # no
```

Why it works: RBAC only adds permissions. A ClusterRole is a list of allowed verbs on resources, and a ClusterRoleBinding hands it to a subject for the whole cluster, which is the only way to grant cluster-scoped resources such as nodes. A Role with a RoleBinding is valid in one namespace only, so the Deployment rights stop at `xb-02`. `kubectl create role --resource=deployments` fills in the `apps` API group for you. `auth can-i --as` asks the API server the same question it would answer for a real request from that ServiceAccount; nothing grants `delete` on nodes, so the answer is `no`.
