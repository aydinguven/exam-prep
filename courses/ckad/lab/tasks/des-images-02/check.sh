#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
IMG=localhost/stockapi:2.0
# The image is in the lab user's own store. "podman image inspect" prints a JSON list with one entry.
INSPECT="as_user 'podman image inspect $IMG'"

check "Image stockapi:2.0 exists in the store of user ubuntu" as_user "podman image exists $IMG"
check "The image sets APP_ENV to production" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.Env[] | select(startswith(\"APP_ENV=\"))')\" = 'APP_ENV=production' ]"
check "The image runs as user 10001" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.User')\" = '10001' ]"
check "The image has the label team=payments" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.Labels.team')\" = 'payments' ]"
check "The image still starts httpd on port 8080 from /srv/www" bash -c "[ \"\$($INSPECT | jq -r '.[0].Config.Cmd | join(\" \")')\" = 'httpd -f -p 8080 -h /srv/www' ]"
