#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# -f also removes stopped containers that were started from the image.
as_user "podman rmi -f localhost/regionping:1.0" >/dev/null 2>&1 || true
rm -rf /opt/ckad/des-images-03
