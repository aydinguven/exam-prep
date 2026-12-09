#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-crd-01
RES=featureflags.envcrd01.example.com
F=/opt/ckad/env-crd-01/shortname.txt

check "A custom resource named dark-mode of the installed kind exists in namespace env-crd-01" kubectl -n $NS get $RES dark-mode
check "Its feature key is ui.dark-mode and the feature is switched on" bash -c "[ \"\$(kubectl -n $NS get $RES dark-mode -o jsonpath='{.spec.flagKey}/{.spec.enabled}')\" = 'ui.dark-mode/true' ]"
check "Its rollout share is 25" bash -c "[ \"\$(kubectl -n $NS get $RES dark-mode -o jsonpath='{.spec.rolloutPercent}')\" = '25' ]"
check "/opt/ckad/env-crd-01/shortname.txt holds the short name of the kind" bash -c "[ \"\$(tr -d '[:space:]' < $F)\" = 'ff' ]"
