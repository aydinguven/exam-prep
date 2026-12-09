#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/des-images-03

as_user "podman rmi -f localhost/regionping:1.0" >/dev/null 2>&1 || true
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# Quoted heredoc: ${REGION} must reach the Dockerfile as written, the container's shell expands it.
cat >"$DIR/Dockerfile" <<'DOCKERFILE'
FROM docker.io/library/busybox:1.36
ENV REGION=unset
CMD ["sh", "-c", "echo regionping:${REGION}:ok"]
DOCKERFILE
chown -R "$LAB_USER": "$DIR"
