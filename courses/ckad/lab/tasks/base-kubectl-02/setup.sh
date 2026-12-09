#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/base-kubectl-02

fresh_ns base-kubectl-02
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
