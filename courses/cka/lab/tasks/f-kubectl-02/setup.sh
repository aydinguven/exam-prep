#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/f-kubectl-02

fresh_ns f-kubectl-02
rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"
