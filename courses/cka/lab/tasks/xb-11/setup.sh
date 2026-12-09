#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/xb-11

# Remove a bootstrap token left by an earlier attempt.
if [ -f "$DIR/join.sh" ]; then
  tok="$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$DIR/join.sh" | head -1 || true)"
  if [ -n "$tok" ]; then
    kubectl -n kube-system delete secret "bootstrap-token-${tok%%.*}" --ignore-not-found >/dev/null 2>&1 || true
  fi
fi

fresh_ns xb-11
rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"
