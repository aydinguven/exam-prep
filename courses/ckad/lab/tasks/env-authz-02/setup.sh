#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-authz-02

fresh_ns $NS
kubectl -n $NS create serviceaccount release-watcher >/dev/null

# The break: Deployments are in the API group "apps", the Role names the core group "".
# The container asks the API for the Deployments every 10 seconds and logs the outcome.
# If the request cannot be made at all, it logs the same Forbidden line.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: deployment-reader
rules:
- apiGroups: [""]
  resources: ["deployments"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: release-watcher-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: deployment-reader
subjects:
- kind: ServiceAccount
  name: release-watcher
  namespace: env-authz-02
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: release-watcher
  labels:
    app: release-watcher
spec:
  replicas: 1
  selector:
    matchLabels:
      app: release-watcher
  template:
    metadata:
      labels:
        app: release-watcher
    spec:
      serviceAccountName: release-watcher
      terminationGracePeriodSeconds: 5
      containers:
      - name: watcher
        image: nginx:1.27
        command: ["/bin/sh", "-c"]
        args:
        - |
          SA=/var/run/secrets/kubernetes.io/serviceaccount
          URL=https://kubernetes.default.svc/apis/apps/v1/namespaces/env-authz-02/deployments
          while true; do
            code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 --cacert $SA/ca.crt -H "Authorization: Bearer $(cat $SA/token)" "$URL" 2>/dev/null)
            if [ "$code" = "200" ]; then
              echo "$(date +%T) ok: listed the Deployments of namespace env-authz-02"
            else
              echo "$(date +%T) Error from server (Forbidden): deployments.apps is forbidden: User \"system:serviceaccount:env-authz-02:release-watcher\" cannot list resource \"deployments\" in API group \"apps\" in the namespace \"env-authz-02\""
            fi
            sleep 10
          done
YAML

kubectl -n $NS rollout status deployment/release-watcher --timeout=180s
