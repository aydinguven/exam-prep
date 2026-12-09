#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/des-images-03
IMG=localhost/regionping:1.0
INSPECT="as_user 'podman image inspect $IMG'"

check "Image regionping:1.0 exists in the store of user ubuntu" as_user "podman image exists $IMG"
check "The image was built from the given Dockerfile (its default REGION is unset)" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.Env[] | select(startswith(\"REGION=\"))')\" = 'REGION=unset' ]"
check "/opt/ckad/des-images-03/output.txt holds the line the container prints with REGION=eu-north" bash -c "[ \"\$(tr -d '[:space:]' <$DIR/output.txt)\" = 'regionping:eu-north:ok' ]"
check "/opt/ckad/des-images-03/regionping.tar is a docker archive of regionping:1.0" bash -c "tar -xOf $DIR/regionping.tar manifest.json | jq -e '.[0].RepoTags | index(\"$IMG\")'"
