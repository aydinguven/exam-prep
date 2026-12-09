#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-crd-02
DIR=/opt/cka/arch-crd-02
CRD=caches.arch-crd-02.example.com

rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"

kubectl delete crd "$CRD" --ignore-not-found --timeout=60s >/dev/null 2>&1
kubectl delete clusterrolebinding arch-crd-02-cache-operator --ignore-not-found >/dev/null
kubectl delete clusterrole arch-crd-02-cache-operator --ignore-not-found >/dev/null
fresh_ns "$NS"

# The custom resource type.
kubectl apply -f - >/dev/null <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: caches.arch-crd-02.example.com
spec:
  group: arch-crd-02.example.com
  scope: Namespaced
  names:
    plural: caches
    singular: cache
    kind: Cache
    shortNames:
    - cch
  versions:
  - name: v1alpha1
    served: true
    storage: false
    deprecated: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            x-kubernetes-preserve-unknown-fields: true
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        required:
        - spec
        properties:
          spec:
            type: object
            required:
            - engine
            - sizeMi
            properties:
              engine:
                type: string
                description: Cache engine to run.
                enum:
                - redis
                - memcached
              sizeMi:
                type: integer
                description: Memory for the cache in mebibytes.
                minimum: 64
              replicas:
                type: integer
                description: Number of cache Pods.
                default: 1
                minimum: 1
    additionalPrinterColumns:
    - name: Engine
      type: string
      jsonPath: .spec.engine
    - name: SizeMi
      type: integer
      jsonPath: .spec.sizeMi
    - name: Age
      type: date
      jsonPath: .metadata.creationTimestamp
EOF

# A stand-in for the operator: a Deployment with its own ServiceAccount and RBAC.
# It does not reconcile anything; the task is about inspecting it.
kubectl apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: cache-operator
  namespace: arch-crd-02
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: arch-crd-02-cache-operator
rules:
- apiGroups: ["arch-crd-02.example.com"]
  resources: ["caches", "caches/status"]
  verbs: ["get", "list", "watch", "update", "patch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: arch-crd-02-cache-operator
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: arch-crd-02-cache-operator
subjects:
- kind: ServiceAccount
  name: cache-operator
  namespace: arch-crd-02
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache-operator
  namespace: arch-crd-02
  labels:
    app.kubernetes.io/name: cache-operator
spec:
  replicas: 1
  selector:
    matchLabels:
      app.kubernetes.io/name: cache-operator
  template:
    metadata:
      labels:
        app.kubernetes.io/name: cache-operator
    spec:
      serviceAccountName: cache-operator
      containers:
      - name: manager
        image: registry.k8s.io/pause:3.10
EOF

kubectl wait --for=condition=Established "crd/$CRD" --timeout=60s >/dev/null
kubectl -n "$NS" rollout status deployment/cache-operator --timeout=120s
