#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-deprecations-02
DIR=/opt/ckad/obs-deprecations-02

check "Deployment catalog has 2 of 2 replicas ready with image nginx:1.27" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy catalog -o jsonpath='{.spec.replicas}/{.status.readyReplicas}/{.spec.template.spec.containers[?(@.name==\"web\")].image}')\" = '2/2/nginx:1.27' ]"
check "Service catalog has the 2 Pods of the Deployment behind it" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=catalog -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
check "Ingress catalog has class traefik and host catalog.example.test" bash -c "[ \"\$(kubectl -n $NS get ingress catalog -o jsonpath='{.spec.ingressClassName}/{.spec.rules[0].host}')\" = 'traefik/catalog.example.test' ]"
check "Ingress catalog routes path /items with pathType Prefix" bash -c "[ \"\$(kubectl -n $NS get ingress catalog -o jsonpath='{.spec.rules[0].http.paths[0].path} {.spec.rules[0].http.paths[0].pathType}')\" = '/items Prefix' ]"
check "The backend of that path is Service catalog on port number 8080" bash -c "[ \"\$(kubectl -n $NS get ingress catalog -o jsonpath='{.spec.rules[0].http.paths[0].backend.service.name}:{.spec.rules[0].http.paths[0].backend.service.port.number}')\" = 'catalog:8080' ]"
check "File /opt/ckad/obs-deprecations-02/pdb-version.txt holds the group/version of PodDisruptionBudget" bash -c "[ \"\$(tr -d '[:space:]' <$DIR/pdb-version.txt)\" = 'policy/v1' ]"
