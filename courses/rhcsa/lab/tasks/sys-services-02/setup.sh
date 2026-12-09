#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rpm -q grubby >/dev/null 2>&1 || dnf -y install grubby >/dev/null

bash "$LAB_DIR/tasks/sys-services-02/reset.sh"

S=/opt/rhcsa/sys-services-02
mkdir -p "$S"
grubby --default-kernel >"$S/default-kernel"
[ -s "$S/default-kernel" ] || { echo "grubby reports no default kernel on cp1." >&2; exit 1; }

echo "Ready. No boot entry has the argument audit_backlog_limit yet."
