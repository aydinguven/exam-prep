#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

as_user "podman rmi -f localhost/greeter:1.0 localhost/greeter:stable" >/dev/null 2>&1 || true
rm -rf /opt/ckad/des-images-01
