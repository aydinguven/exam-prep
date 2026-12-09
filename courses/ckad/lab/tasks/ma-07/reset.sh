#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

as_user "podman rmi -f localhost/bookshelf:2.4" >/dev/null 2>&1 || true
rm -rf /opt/ckad/ma-07
