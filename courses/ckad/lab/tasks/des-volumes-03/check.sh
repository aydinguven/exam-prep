#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-03

check "Pod uploader uses the claim uploads-data" bash -c "[ \"\$(kubectl -n $NS get pod uploader -o jsonpath='{.spec.volumes[*].persistentVolumeClaim.claimName}')\" = 'uploads-data' ]"
check "uploads-data is the only claim in the namespace and is Bound on StorageClass local-path with 1Gi" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get pvc -o jsonpath='{range .items[*]}{.metadata.name}/{.status.phase}/{.spec.storageClassName}/{.spec.resources.requests.storage} {end}' | xargs)\" = 'uploads-data/Bound/local-path/1Gi' ]"
check "Pod uploader is Running with image busybox:1.36 and the claim mounted at /srv/uploads" wait_for 90 bash -c 'V="$(kubectl -n des-volumes-03 get pod uploader -o jsonpath="{.spec.volumes[?(@.persistentVolumeClaim.claimName==\"uploads-data\")].name}")"; [ -n "$V" ] && [ "$(kubectl -n des-volumes-03 get pod uploader -o jsonpath="{.status.phase} {.spec.containers[*].image} {.spec.containers[*].volumeMounts[?(@.mountPath==\"/srv/uploads\")].name}")" = "Running busybox:1.36 $V" ]'
check "The container wrote /srv/uploads/.ready on the volume" wait_for 20 kubectl -n $NS exec uploader -- test -f /srv/uploads/.ready
