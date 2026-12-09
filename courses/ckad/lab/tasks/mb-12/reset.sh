#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

as_user "podman rmi -f localhost/labelprinter:3.1" >/dev/null 2>&1 || true
rm -rf /opt/ckad/mb-12
