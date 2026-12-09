#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-helm-02

check "Release shop is deployed and its history has at least 4 revisions" bash -c "[ \"\$(helm -n $NS list --deployed -q --filter '^shop\$')\" = 'shop' ] && [ \"\$(helm -n $NS history shop -o json | jq length)\" -ge 4 ]"
check "A revision after the failed upgrade has exactly the values of revision 1 again (the rollback)" bash -c "want=\$(helm -n $NS get values shop --revision 1 -o json | jq -cS .); [ -n \"\$want\" ] || exit 1; for r in 3 4 5 6 7 8 9 10 11 12; do got=\$(helm -n $NS get values shop --revision \$r -o json 2>/dev/null | jq -cS . 2>/dev/null); [ \"\$got\" = \"\$want\" ] && exit 0; done; exit 1"
check "The current values of release shop are image.tag 1.28, replicaCount 3 and service.port 8080" bash -c "[ \"\$(helm -n $NS get values shop -o json | jq -r '\"\(.image.tag)/\(.replicaCount)/\(.service.port)\"')\" = '1.28/3/8080' ]"
check "Deployment shop-catalog runs image nginx:1.28" bash -c "[ \"\$(kubectl -n $NS get deployment shop-catalog -o jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].image}')\" = 'nginx:1.28' ]"
check "Deployment shop-catalog has 3 replicas, all updated and ready, and no old Pods are left" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deployment shop-catalog -o jsonpath='{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '3/3/3/3' ]"
