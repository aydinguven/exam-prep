#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/ma-07

as_user "podman rmi -f localhost/bookshelf:2.4" >/dev/null 2>&1 || true
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

cat >"$DIR/Dockerfile" <<'DOCKERFILE'
FROM docker.io/library/busybox:1.36
COPY titles.txt /srv/titles.txt
EXPOSE 8081
CMD ["httpd", "-f", "-p", "8081", "-h", "/srv"]
DOCKERFILE
printf 'Dune\nEmma\nUlysses\n' >"$DIR/titles.txt"
chown -R "$LAB_USER": "$DIR"
