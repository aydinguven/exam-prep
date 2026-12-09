#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/arch-interfaces-01

rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"
