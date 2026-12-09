#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-10
CRD=deliverywindows.mb10.example.com

# Deleting the CRD first also removes every object of the kind left from an earlier run.
kubectl delete crd "$CRD" --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
fresh_ns $NS

# The group contains the task id, so the CRD cannot collide with another task.
kubectl apply -f - >/dev/null <<'YAML'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: deliverywindows.mb10.example.com
spec:
  group: mb10.example.com
  scope: Namespaced
  names:
    plural: deliverywindows
    singular: deliverywindow
    kind: DeliveryWindow
    shortNames:
    - dwin
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        description: A time of day in which a depot accepts deliveries.
        required:
        - spec
        properties:
          spec:
            type: object
            required:
            - depot
            - opensAt
            - closesAt
            properties:
              depot:
                type: string
                description: Name of the depot the window belongs to, for example berlin-1.
              opensAt:
                type: integer
                description: Hour of the day at which the window opens, from 0 to 23.
                minimum: 0
                maximum: 23
              closesAt:
                type: integer
                description: Hour of the day at which the window closes, from 1 to 24.
                minimum: 1
                maximum: 24
              vehicle:
                type: string
                description: Largest vehicle the depot accepts in this window.
                enum:
                - van
                - truck
                - trailer
              express:
                type: boolean
                description: Whether express deliveries are accepted in this window.
    additionalPrinterColumns:
    - name: Depot
      type: string
      jsonPath: .spec.depot
    - name: Opens
      type: integer
      jsonPath: .spec.opensAt
    - name: Closes
      type: integer
      jsonPath: .spec.closesAt
YAML

kubectl wait --for=condition=Established "crd/$CRD" --timeout=60s >/dev/null
