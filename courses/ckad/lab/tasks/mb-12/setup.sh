#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/mb-12

as_user "podman rmi -f localhost/labelprinter:3.1" >/dev/null 2>&1 || true
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

cat >"$DIR/Dockerfile" <<'DOCKERFILE'
FROM docker.io/library/busybox:1.36
WORKDIR /srv/labels
COPY sample-label.txt /srv/labels/index.html
EXPOSE 8090
CMD ["httpd", "-f", "-p", "8090", "-h", "/srv/labels"]
DOCKERFILE
printf 'PARCEL 0042-DE\nDOCK 12\n' >"$DIR/sample-label.txt"
chown -R "$LAB_USER": "$DIR"
