#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-kustomize-03
DIR=/opt/ckad/dep-kustomize-03
# Name of the ConfigMap that container app of the live Deployment loads with envFrom.
REF="kubectl -n $NS get deployment reports -o jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].envFrom[*].configMapRef.name}'"

check "The staging overlay renders one ConfigMap named report-settings-<hash>, and base/deployment.yaml is unchanged" bash -c "grep -q 'image: nginx:1.27\$' $DIR/base/deployment.yaml && ! grep -Eq 'envFrom|resources|configMap' $DIR/base/deployment.yaml && [ \"\$(kubectl kustomize $DIR/overlays/staging | grep -Ec '^  name: report-settings-[a-z0-9]{10}\$')\" = '1' ]"
check "Container app of Deployment reports loads exactly the ConfigMap that the overlay renders, with envFrom" bash -c "ref=\$($REF); [ -n \"\$ref\" ] && [ \"\$ref\" = \"\$(kubectl kustomize $DIR/overlays/staging | grep -E '^  name: report-settings-[a-z0-9]{10}\$' | tr -d ' ' | cut -d: -f2)\" ]"
check "That ConfigMap exists in namespace dep-kustomize-03 with the keys REPORT_FORMAT=pdf and CACHE_TTL=120" bash -c "ref=\$($REF); [ -n \"\$ref\" ] && [ \"\$(kubectl -n $NS get configmap \"\$ref\" -o jsonpath='{.data.REPORT_FORMAT}/{.data.CACHE_TTL}')\" = 'pdf/120' ]"
check "Container app requests cpu 100m and memory 64Mi" bash -c "[ \"\$(kubectl -n $NS get deployment reports -o jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].resources.requests.cpu}/{.spec.template.spec.containers[?(@.name==\"app\")].resources.requests.memory}')\" = '100m/64Mi' ]"
check "Deployment reports is rolled out and its Pod has REPORT_FORMAT=pdf in the environment" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deployment reports -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '1/1/1' ] && [ \"\$(kubectl -n $NS exec deployment/reports -c app -- printenv REPORT_FORMAT)\" = 'pdf' ]"
