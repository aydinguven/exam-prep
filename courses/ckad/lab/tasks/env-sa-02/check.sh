#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=env-sa-02
export F=/opt/ckad/env-sa-02/token.txt
export WANT=system:serviceaccount:env-sa-02:svc-blue
# Prints the decoded payload (the middle part) of the JWT in $F. A JWT is base64url without
# padding, so the alphabet is mapped back and the "=" signs are added before base64 -d.
export PAYLOAD='p=$(tr -d "[:space:]" <"$F" | cut -s -d. -f2 | tr "_-" "/+"); while [ $(( ${#p} % 4 )) -ne 0 ]; do p="$p="; done; printf "%s" "$p" | base64 -d'
# Asks the API server who the token in $F is (a TokenReview is answered, never stored).
export REVIEW='printf "{\"apiVersion\":\"authentication.k8s.io/v1\",\"kind\":\"TokenReview\",\"spec\":{\"token\":\"%s\"}}" "$(tr -d "[:space:]" <"$F")" | kubectl create -f - -o jsonpath="{.status.authenticated}/{.status.user.username}"'

check "Deployment watcher has 2 ready replicas and all its Pods run under the ServiceAccount that may list Pods" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy watcher -o jsonpath='{.status.readyReplicas}')/\$(kubectl -n $NS get pods -l app=watcher -o jsonpath='{.items[*].spec.serviceAccountName}')\" = '2/svc-blue svc-blue' ]"
check "/opt/ckad/env-sa-02/token.txt holds a token whose subject is that ServiceAccount" bash -c '[ "$(eval "$PAYLOAD" | jq -r .sub)" = "$WANT" ]'
check "The token was issued for 2 hours (exp minus iat is 7200 seconds)" bash -c '[ "$(eval "$PAYLOAD" | jq -r ".exp - .iat")" = "7200" ]'
check "The API server accepts the token as that ServiceAccount" bash -c '[ "$(eval "$REVIEW")" = "true/$WANT" ]'
