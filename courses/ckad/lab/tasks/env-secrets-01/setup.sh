#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing but an empty namespace: the user creates the Secret and the Pod.
fresh_ns env-secrets-01
