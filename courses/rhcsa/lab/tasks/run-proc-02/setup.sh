#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/run-proc-02/reset.sh"

D=/opt/rhcsa/run-proc-02
mkdir -p "$D"
chmod a+rx /opt/rhcsa
chown "$LAB_USER": "$D"

# The program the user starts. It sleeps, and ends by itself after four hours.
cat >"$D/malachite-job" <<'EOF'
#!/bin/bash
end=$((SECONDS + 14400))
while [ "$SECONDS" -lt "$end" ]; do sleep 2; done
EOF
chmod 755 "$D/malachite-job"

# A profile that is not the recommended one.
systemctl enable --now tuned >/dev/null 2>&1
REC="$(tuned-adm recommend 2>/dev/null || true)"
[ -n "$REC" ] || { echo "tuned-adm recommend names no profile on cp1." >&2; exit 1; }
ALT=throughput-performance
if [ "$REC" = "$ALT" ]; then ALT=balanced; fi
tuned-adm profile "$ALT" >/dev/null

echo "Ready. The tuning profile is $ALT, and $D/malachite-job is not running."
