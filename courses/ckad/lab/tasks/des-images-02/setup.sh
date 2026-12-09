#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/des-images-02

as_user "podman rmi -f localhost/stockapi:2.0" >/dev/null 2>&1 || true
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

cat >"$DIR/Dockerfile" <<'DOCKERFILE'
FROM docker.io/library/busybox:1.36
WORKDIR /srv/www
COPY index.html /srv/www/index.html
ENV APP_ENV=development
EXPOSE 8080
CMD ["httpd", "-f", "-p", "8080", "-h", "/srv/www"]
DOCKERFILE
echo "stockapi: 42 items in stock" >"$DIR/index.html"
chown -R "$LAB_USER": "$DIR"
