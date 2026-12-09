#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/run-proc-02

check "The recommended tuned profile is active and tuned starts at boot" bash -c 'r="$(tuned-adm recommend)" && [ -n "$r" ] && tuned-adm active | grep -q "profile: $r\$" && grep -qx "$r" /etc/tuned/active_profile && systemctl is-active --quiet tuned && systemctl is-enabled --quiet tuned'
check "malachite-profile.txt holds the name of the recommended profile" bash -c 'r="$(tuned-adm recommend)" && [ -n "$r" ] && [ "$(tr -d "[:space:]" <"$D/malachite-profile.txt")" = "$r" ]'
check "malachite-job is running with a nice value of 12" bash -c '[ "$(ps -C malachite-job -o ni= | tr -d " " | sort -u)" = 12 ]'
