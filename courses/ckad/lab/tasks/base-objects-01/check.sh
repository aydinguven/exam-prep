#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-objects-01
# Output options that print only Pod names, one per line.
NAMES="--no-headers -o custom-columns=NAME:.metadata.name"

check "The selector tier=backend matches exactly the Pods db-1, worker-1 and worker-2" bash -c "[ \"\$(kubectl -n $NS get pods -l tier=backend $NAMES | sort | xargs)\" = 'db-1 worker-1 worker-2' ]"
check "The selector env=qa matches exactly api-1, api-2 and worker-1, and env=prod still matches exactly api-3, db-1 and worker-2" bash -c "[ \"\$(kubectl -n $NS get pods -l env=qa $NAMES | sort | xargs) / \$(kubectl -n $NS get pods -l env=prod $NAMES | sort | xargs)\" = 'api-1 api-2 worker-1 / api-3 db-1 worker-2' ]"
check "The selector !canary matches all six Pods, so none carries the label canary" bash -c "[ \"\$(kubectl -n $NS get pods -l '!canary' $NAMES | sort | xargs)\" = 'api-1 api-2 api-3 db-1 worker-1 worker-2' ]"
check "The annotation owner=payments is on api-1, api-2 and api-3 and on no other Pod" bash -c "[ \"\$(kubectl -n $NS get pods --no-headers -o custom-columns=NAME:.metadata.name,OWNER:.metadata.annotations.owner | sort | xargs)\" = 'api-1 payments api-2 payments api-3 payments db-1 <none> worker-1 <none> worker-2 <none>' ]"
