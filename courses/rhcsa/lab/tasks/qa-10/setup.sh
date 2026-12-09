#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-10/reset.sh"

D=/opt/rhcsa/qa-10
B=/root/rhcsa-backup/qa-10
mkdir -p "$D" "$B"

# Started as "/bin/bash <script>", so the script path is in the command line of the process.
cat >"$D/seine-calc" <<'EOF'
#!/bin/bash
while :; do sleep 5; done
EOF
chmod 755 "$D/seine-calc"

systemd-run --quiet --unit=seine-calc /bin/bash "$D/seine-calc"
wait_for 20 pgrep -f "$D/seine-[c]alc"
systemctl show -p MainPID --value seine-calc.service >"$B/calc.pid"

# A profile that is not the one tuned recommends for this machine.
systemctl enable --now tuned >/dev/null 2>&1 || true
rec="$(tuned-adm recommend 2>/dev/null || true)"
other=balanced
if [ "$rec" = balanced ]; then other=powersave; fi
tuned-adm profile "$other" >/dev/null 2>&1 || true
echo "Ready. seine-calc is running and the tuning profile is $other."
