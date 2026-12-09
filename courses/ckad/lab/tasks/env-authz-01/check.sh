#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-authz-01
SA=system:serviceaccount:env-authz-01:log-collector

check "Role pod-log-reader exists and RoleBinding log-collector-binding refers to it" bash -c "kubectl -n $NS get role pod-log-reader >/dev/null && [ \"\$(kubectl -n $NS get rolebinding log-collector-binding -o jsonpath='{.roleRef.kind}/{.roleRef.name}')\" = 'Role/pod-log-reader' ]"
check "ServiceAccount log-collector can get, list and watch Pods in namespace env-authz-01" bash -c "[ \"\$(for v in get list watch; do kubectl auth can-i \$v pods -n $NS --as=$SA 2>/dev/null; done | cut -d' ' -f1 | xargs)\" = 'yes yes yes' ]"
check "ServiceAccount log-collector can get the logs of Pods (pods/log)" bash -c "[ \"\$(kubectl auth can-i get pods --subresource=log -n $NS --as=$SA 2>/dev/null | cut -d' ' -f1)\" = 'yes' ]"
check "ServiceAccount log-collector can list Pods but cannot create or delete Pods, get Secrets, list ConfigMaps or list Deployments" bash -c "[ \"\$(for q in 'list pods' 'create pods' 'delete pods' 'get secrets' 'list configmaps' 'list deployments.apps'; do kubectl auth can-i \$q -n $NS --as=$SA 2>/dev/null; done | cut -d' ' -f1 | xargs)\" = 'yes no no no no no' ]"
check "ServiceAccount log-collector can list Pods in env-authz-01 but not in namespace default" bash -c "[ \"\$(for n in $NS default; do kubectl auth can-i list pods -n \$n --as=$SA 2>/dev/null; done | cut -d' ' -f1 | xargs)\" = 'yes no' ]"
