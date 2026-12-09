#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-helm-03
DIR=/opt/ckad/dep-helm-03

check "/opt/ckad/dep-helm-03/debug-release.txt names the release that sets logLevel to debug" bash -c "[ \"\$(tr -d '[:space:]' <$DIR/debug-release.txt)\" = 'sms' ]"
check "Release push is no longer in the release list of the namespace" bash -c "helm -n $NS list -q >/dev/null && [ \"\$(helm -n $NS list -q | grep -cx push)\" = '0' ]"
check "No Deployment, Service or ConfigMap of release push is left" wait_for 30 bash -c "set -o pipefail; [\"\$(kubectl -n $NS get deployments,services,configmaps -l app.kubernetes.io/instance=push -o name | wc -l | tr -d ' ')\" = '0' ]"
check "Releases mail and sms are the only ones left, both deployed and still at revision 1" bash -c "[ \"\$(helm -n $NS list --deployed -o json | jq -r '[.[] | \"\(.name)=\(.revision)\"] | sort | join(\" \")')\" = 'mail=1 sms=1' ]"
check "Deployments mail-notifier (2 ready) and sms-notifier (1 ready) are the only Deployments in the namespace" bash -c "[ \"\$(kubectl -n $NS get deployments -o jsonpath='{range .items[*]}{.metadata.name}={.status.readyReplicas} {end}' | xargs)\" = 'mail-notifier=2 sms-notifier=1' ]"
