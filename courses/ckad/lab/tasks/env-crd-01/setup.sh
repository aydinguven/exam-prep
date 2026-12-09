#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-crd-01
DIR=/opt/ckad/env-crd-01
CRD=featureflags.envcrd01.example.com

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# Deleting the CRD first also removes every object of the kind left from an earlier run.
kubectl delete crd "$CRD" --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
fresh_ns $NS

# The group contains the task id, so the CRD cannot collide with another task.
kubectl apply -f - >/dev/null <<'YAML'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: featureflags.envcrd01.example.com
spec:
  group: envcrd01.example.com
  scope: Namespaced
  names:
    plural: featureflags
    singular: featureflag
    kind: FeatureFlag
    shortNames:
    - ff
  versions:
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
            - flagKey
            - enabled
            properties:
              flagKey:
                type: string
                description: The key the application looks up, for example checkout.new-cart.
              enabled:
                type: boolean
                description: Whether the feature is switched on.
              rolloutPercent:
                type: integer
                description: Share of the users that get the feature, from 0 to 100.
                minimum: 0
                maximum: 100
    additionalPrinterColumns:
    - name: Key
      type: string
      jsonPath: .spec.flagKey
    - name: Enabled
      type: boolean
      jsonPath: .spec.enabled
    - name: Rollout
      type: integer
      jsonPath: .spec.rolloutPercent
YAML

kubectl wait --for=condition=Established "crd/$CRD" --timeout=60s >/dev/null
