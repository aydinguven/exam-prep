#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

as_user "podman rmi -f localhost/stockapi:2.0" >/dev/null 2>&1 || true
rm -rf /opt/ckad/des-images-02
