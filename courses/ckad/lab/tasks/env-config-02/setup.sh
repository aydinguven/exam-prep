#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-02
DIR=/opt/ckad/env-config-02

fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# A second nginx server block: valid on its own, so the Pod starts once it is mounted.
cat >"$DIR/health.conf" <<'CONF'
server {
    listen 8081;
    location /healthz {
        default_type text/plain;
        return 200 "edge is healthy\n";
    }
}
CONF
chown -R "$LAB_USER": "$DIR"
