#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

systemctl stop malachite-job.service >/dev/null 2>&1 || true
pkill -KILL -x malachite-job >/dev/null 2>&1 || true
rm -rf /opt/rhcsa/run-proc-02

# Back to the profile tuned recommends for this machine (virtual-guest on the lab VMs).
systemctl enable --now tuned >/dev/null 2>&1 || true
REC="$(tuned-adm recommend 2>/dev/null || true)"
if [ -n "$REC" ]; then tuned-adm profile "$REC" >/dev/null 2>&1 || true; fi
exit 0
