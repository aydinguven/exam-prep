#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sys-services-01/reset.sh"

B=/root/rhcsa-backup/sys-services-01
mkdir -p "$B"

rpm -q chrony >/dev/null 2>&1 || dnf -y install chrony >/dev/null
cp -p /etc/chrony.conf "$B/chrony.conf"
systemctl enable --now chronyd >/dev/null 2>&1 || true

# Three dummy services. They live in /usr/lib/systemd/system so that they can be masked:
# a unit file in /etc/systemd/system is in the way of the mask link.
for name in agent cache relay; do
  printf '%s\n' '[Unit]' "Description=Spruce $name (lab service that only sleeps)" '' '[Service]' 'ExecStart=/usr/bin/sleep infinity' '' '[Install]' 'WantedBy=multi-user.target' >"/usr/lib/systemd/system/spruce-$name.service"
  chmod 644 "/usr/lib/systemd/system/spruce-$name.service"
done
restorecon /usr/lib/systemd/system/spruce-*.service 2>/dev/null || true
systemctl daemon-reload

# Starting state: agent and relay run and are enabled, cache is off.
systemctl enable --now spruce-agent.service spruce-relay.service >/dev/null 2>&1
systemctl disable --now spruce-cache.service >/dev/null 2>&1 || true

echo "Ready. spruce-agent and spruce-relay are running; spruce-cache is not."
