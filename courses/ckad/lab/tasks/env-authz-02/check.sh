#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-authz-02
SA=system:serviceaccount:env-authz-02:release-watcher

check "ServiceAccount release-watcher can get, list and watch Deployments in namespace env-authz-02" bash -c "[ \"\$(for v in get list watch; do kubectl auth can-i \$v deployments.apps -n $NS --as=$SA 2>/dev/null; done | cut -d' ' -f1 | xargs)\" = 'yes yes yes' ]"
check "Role deployment-reader has a rule for the API group apps and RoleBinding release-watcher-binding still grants it to ServiceAccount release-watcher" bash -c "kubectl -n $NS get role deployment-reader -o jsonpath='{.rules[*].apiGroups[*]}' | tr ' ' '\n' | grep -qx apps && [ \"\$(kubectl -n $NS get rolebinding release-watcher-binding -o jsonpath='{.roleRef.kind}/{.roleRef.name}/{.subjects[*].kind}/{.subjects[*].namespace}/{.subjects[*].name}')\" = 'Role/deployment-reader/ServiceAccount/env-authz-02/release-watcher' ]"
check "ServiceAccount release-watcher can list Deployments but cannot create or delete Deployments, list Pods, get Secrets or list ConfigMaps" bash -c "[ \"\$(for q in 'list deployments.apps' 'create deployments.apps' 'delete deployments.apps' 'list pods' 'get secrets' 'list configmaps'; do kubectl auth can-i \$q -n $NS --as=$SA 2>/dev/null; done | cut -d' ' -f1 | xargs)\" = 'yes no no no no no' ]"
check "ServiceAccount release-watcher can list Deployments in env-authz-02 but not in namespace default" bash -c "[ \"\$(for n in $NS default; do kubectl auth can-i list deployments.apps -n \$n --as=$SA 2>/dev/null; done | cut -d' ' -f1 | xargs)\" = 'yes no' ]"
