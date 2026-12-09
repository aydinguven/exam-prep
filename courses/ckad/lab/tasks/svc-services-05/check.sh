#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-05
URL=http://store.svc-services-05-db.svc.cluster.local:8080

check "The frontend container sees BACKEND_URL as http://store.svc-services-05-db.svc.cluster.local:8080" wait_for 20 bash -c "[ \"\$(kubectl -n $NS exec deploy/frontend -c app -- printenv BACKEND_URL)\" = '$URL' ]"
check "A request from the frontend Pod to its BACKEND_URL is answered" wait_for 6 kubectl -n $NS exec deploy/frontend -c app -- sh -c 'wget -q -O /dev/null -T 5 "$BACKEND_URL"'
check "The log of frontend reports backend ok" wait_for 12 bash -c "kubectl -n $NS logs deploy/frontend -c app --tail=2 | grep -qx 'backend ok'"
