#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/des-images-01

as_user "podman rmi -f localhost/greeter:1.0 localhost/greeter:stable" >/dev/null 2>&1 || true
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

cat >"$DIR/Dockerfile" <<'DOCKERFILE'
FROM docker.io/library/busybox:1.36
COPY index.html /www/index.html
EXPOSE 8080
CMD ["httpd", "-f", "-p", "8080", "-h", "/www"]
DOCKERFILE
echo "hello from greeter" >"$DIR/index.html"
chown -R "$LAB_USER": "$DIR"
