#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
IMG=localhost/labelprinter:3.1
# The image is in the lab user's own store. "podman image inspect" prints a JSON list with one entry.
INSPECT="as_user 'podman image inspect $IMG'"

check "Image labelprinter:3.1 exists in the store of user ubuntu" as_user "podman image exists $IMG"
check "The image runs as user 2400" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.User')\" = '2400' ]"
check "The image has the label component=label-printer" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.Labels.component')\" = 'label-printer' ]"
check "The image still starts httpd on port 8090 from /srv/labels" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.Cmd | join(\" \")')\" = 'httpd -f -p 8090 -h /srv/labels' ]"
