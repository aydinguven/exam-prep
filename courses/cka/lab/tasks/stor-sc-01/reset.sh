#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete storageclass stor-sc-01-fast stor-sc-01-legacy --ignore-not-found >/dev/null 2>&1 || true
