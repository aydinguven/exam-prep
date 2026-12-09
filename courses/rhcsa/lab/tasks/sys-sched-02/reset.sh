#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

systemctl disable --now rowan-sweep.timer >/dev/null 2>&1 || true
systemctl disable --now rowan-sweep.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/rowan-sweep.timer /etc/systemd/system/rowan-sweep.service
rm -rf /etc/systemd/system/rowan-sweep.timer.d /etc/systemd/system/rowan-sweep.service.d
rm -f /etc/systemd/system/timers.target.wants/rowan-sweep.timer /etc/systemd/system/multi-user.target.wants/rowan-sweep.service
systemctl daemon-reload
systemctl reset-failed rowan-sweep.service rowan-sweep.timer >/dev/null 2>&1 || true
rm -rf /opt/rhcsa/sys-sched-02
exit 0
